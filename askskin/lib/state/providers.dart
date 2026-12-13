import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/daily.dart';
import '../models/skin_analysis.dart';
import '../services/api_service.dart';
import '../services/history_store.dart';
import '../services/lifestyle_context.dart';
import '../services/pattern_analysis.dart';
import '../services/reminder_service.dart';

final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('main()에서 override 됩니다'),
);

// ---------------- 설정 ----------------

class AppSettings {
  final String serverUrl;
  final bool demoMode;
  const AppSettings({required this.serverUrl, required this.demoMode});
}

/// Android 에뮬레이터에서 PC 의 localhost 는 10.0.2.2 입니다.
const kDefaultServerUrl = 'http://10.0.2.2:8000';

class SettingsNotifier extends Notifier<AppSettings> {
  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() => AppSettings(
    serverUrl: _prefs.getString('server_url') ?? kDefaultServerUrl,
    demoMode: _prefs.getBool('demo_mode') ?? true,
  );

  Future<void> update({String? serverUrl, bool? demoMode}) async {
    final next = AppSettings(
      serverUrl: (serverUrl ?? state.serverUrl).trim().replaceAll(
        RegExp(r'/+$'),
        '',
      ),
      demoMode: demoMode ?? state.demoMode,
    );
    await _prefs.setString('server_url', next.serverUrl);
    await _prefs.setBool('demo_mode', next.demoMode);
    state = next;
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

final apiProvider = Provider<ApiService>(
  (ref) => ApiService(ref.watch(settingsProvider.select((s) => s.serverUrl))),
);

/// 설정에 따라 실제 서버 또는 데모 응답을 사용하는 분석 진입점.
final analyzerProvider = Provider<Future<SkinAnalysis> Function(String path)>((
  ref,
) {
  final demo = ref.watch(settingsProvider.select((s) => s.demoMode));
  final api = ref.watch(apiProvider);
  return (path) => demo ? DemoAi.analyze() : api.analyze(path);
});

// ---------------- 진단 이력 ----------------

final historyStoreProvider = Provider((ref) => HistoryStore());

class HistoryNotifier extends AsyncNotifier<List<HistoryEntry>> {
  @override
  Future<List<HistoryEntry>> build() => ref.read(historyStoreProvider).load();

  Future<HistoryEntry> add(String imagePath, SkinAnalysis analysis) async {
    final entry = await ref.read(historyStoreProvider).add(imagePath, analysis);
    state = AsyncData([entry, ...(state.value ?? [])]);
    return entry;
  }

  Future<void> addAll(List<HistoryEntry> entries) async {
    await ref.read(historyStoreProvider).addEntries(entries);
    final next = [...entries, ...(state.value ?? <HistoryEntry>[])]
      ..sort((a, b) => b.date.compareTo(a.date));
    state = AsyncData(next);
  }

  Future<void> remove(HistoryEntry entry) async {
    await ref.read(historyStoreProvider).remove(entry);
    state = AsyncData(
      [...(state.value ?? [])]..removeWhere((e) => e.id == entry.id),
    );
  }

  Future<void> removeMany(Iterable<HistoryEntry> entries) async {
    final ids = entries.map((e) => e.id).toSet();
    await ref.read(historyStoreProvider).removeMany(entries);
    state = AsyncData(
      [...(state.value ?? [])]..removeWhere((e) => ids.contains(e.id)),
    );
  }

  Future<void> clear() async {
    await ref.read(historyStoreProvider).clear();
    state = const AsyncData([]);
  }
}

final historyProvider =
    AsyncNotifierProvider<HistoryNotifier, List<HistoryEntry>>(
      HistoryNotifier.new,
    );

// ---------------- 스킨케어 루틴 ----------------

class RoutineNotifier extends Notifier<RoutineState> {
  static const _key = 'routine_v1';
  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  RoutineState build() {
    final raw = _prefs.getString(_key);
    if (raw == null) return RoutineState.empty;
    try {
      return RoutineState.decode(raw);
    } catch (_) {
      return RoutineState.empty;
    }
  }

  Future<void> _save(RoutineState next) async {
    // 오래된 체크 기록(120일 이전)은 정리
    final cutoff = dayKey(DateTime.now().subtract(const Duration(days: 120)));
    final checks = {
      for (final e in next.checks.entries)
        if (e.key.compareTo(cutoff) >= 0) e.key: e.value,
    };
    state = next.copyWith(checks: checks);
    await _prefs.setString(_key, state.encode());
  }

  Future<void> toggle(DateTime day, String routineId, String stepId) {
    final k = dayKey(day);
    final dayChecks = {
      for (final e in (state.checks[k] ?? {}).entries) e.key: {...e.value},
    };
    final set = dayChecks.putIfAbsent(routineId, () => <String>{});
    if (!set.remove(stepId)) set.add(stepId);
    return _save(state.copyWith(checks: {...state.checks, k: dayChecks}));
  }

  /// 새 루틴을 만들고 반환합니다
  Future<Routine> add(String name, {int minutes = 8 * 60}) async {
    final r = Routine(
      id: 'r${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      notifId: state.nextNotifId,
      reminder: Reminder(enabled: false, minutes: minutes),
    );
    await _save(state.copyWith(routines: [...state.routines, r]));
    return r;
  }

  /// 루틴 수정 (이름·알림·단계). 알림 문구에 이름과 단계 수가 들어가므로 다시 예약합니다.
  Future<void> update(Routine r) async {
    await _save(
      state.copyWith(
        routines: [for (final x in state.routines) x.id == r.id ? r : x],
      ),
    );
    await ReminderService.instance.apply(r);
  }

  Future<void> remove(String id) async {
    final r = state.byId(id);
    if (r == null) return;
    final checks = {
      for (final d in state.checks.entries)
        d.key: {
          for (final c in d.value.entries)
            if (c.key != id) c.key: c.value,
        },
    };
    await _save(
      RoutineState(
        routines: [
          for (final x in state.routines)
            if (x.id != id) x,
        ],
        checks: checks,
      ),
    );
    await ReminderService.instance.cancel(r.notifId);
  }

  /// 앱 시작 시 저장된 알림 설정을 다시 예약 (시간대 변경 등 대비)
  Future<void> rescheduleAll() async {
    for (final r in state.routines) {
      if (r.reminder.enabled) await ReminderService.instance.apply(r);
    }
  }
}

final routineProvider = NotifierProvider<RoutineNotifier, RoutineState>(
  RoutineNotifier.new,
);

// ---------------- 생활 기록 ----------------

class LifestyleNotifier extends Notifier<Map<String, DailyLog>> {
  static const _key = 'lifestyle_v1';
  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  Map<String, DailyLog> build() {
    final raw = _prefs.getString(_key);
    if (raw == null) return const {};
    try {
      final list = jsonDecode(raw) as List;
      return {
        for (final e in list)
          (e as Map)['day'] as String: DailyLog.fromJson(
            Map<String, dynamic>.from(e),
          ),
      };
    } catch (_) {
      return const {};
    }
  }

  DailyLog of(DateTime day) => state[dayKey(day)] ?? DailyLog(day: dayKey(day));

  Future<void> save(DailyLog log) async {
    final next = {...state};
    if (log.isEmpty) {
      next.remove(log.day);
    } else {
      next[log.day] = log;
    }
    await _write(next);
  }

  /// 여러 날을 한 번에 저장 (시연 데이터 등)
  Future<void> saveAll(Iterable<DailyLog> logs) =>
      _write({...state, for (final l in logs) l.day: l});

  /// 지정한 날들의 기록 삭제
  Future<void> removeDays(Iterable<String> days) {
    final next = {...state};
    days.forEach(next.remove);
    return _write(next);
  }

  Future<void> _write(Map<String, DailyLog> next) async {
    state = next;
    await _prefs.setString(
      _key,
      jsonEncode(state.values.map((l) => l.toJson()).toList()),
    );
  }

  Future<void> clear() async {
    state = const {};
    await _prefs.remove(_key);
  }
}

final lifestyleProvider =
    NotifierProvider<LifestyleNotifier, Map<String, DailyLog>>(
      LifestyleNotifier.new,
    );

/// 진단 기록 × 생활 기록 × 루틴 패턴 분석
final patternProvider = Provider<PatternReport>(
  (ref) => analyzePatterns(
    history: ref.watch(historyProvider).value ?? const [],
    logs: ref.watch(lifestyleProvider),
    routine: ref.watch(routineProvider),
  ),
);

// ---------------- 챗봇 ----------------

class ChatState {
  final List<ChatMessage> messages;
  final List<String> quickReplies;
  final bool typing;
  final String? error;

  const ChatState({
    this.messages = const [],
    this.quickReplies = const [],
    this.typing = false,
    this.error,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    List<String>? quickReplies,
    bool? typing,
    String? error,
    bool clearError = false,
  }) => ChatState(
    messages: messages ?? this.messages,
    quickReplies: quickReplies ?? this.quickReplies,
    typing: typing ?? this.typing,
    error: clearError ? null : (error ?? this.error),
  );
}

/// 분석 결과(JSON)를 초기 컨텍스트로 받아 대화를 이어가는 챗봇 세션.
class ChatNotifier extends Notifier<ChatState> {
  ChatNotifier(this.analysis);
  final SkinAnalysis? analysis;

  @override
  ChatState build() {
    Future.microtask(() => _ask(null)); // 진입 즉시 선제적 브리핑
    return const ChatState(typing: true);
  }

  Future<void> send(String text) async {
    final t = text.trim();
    if (t.isEmpty || state.typing) return;
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(role: ChatRole.user, text: t),
      ],
      quickReplies: const [],
    );
    await _ask(t);
  }

  Future<void> retry() async {
    final last = state.messages.lastOrNull;
    await _ask(last?.role == ChatRole.user ? last!.text : null, resend: true);
  }

  Future<void> _ask(String? message, {bool resend = false}) async {
    state = state.copyWith(typing: true, clearError: true);
    final demo = ref.read(settingsProvider).demoMode;
    // 서버에는 이번 메시지를 제외한 이전 대화만 history 로 보냅니다.
    final history = message == null
        ? state.messages
        : state.messages.sublist(0, state.messages.length - 1);
    // 매 질문마다 최신 생활 기록을 함께 보냅니다 (대화 중 기록을 추가해도 반영)
    final lifestyle = buildLifestyleContext(
      logs: ref.read(lifestyleProvider),
      routine: ref.read(routineProvider),
      report: ref.read(patternProvider),
    );
    try {
      final r = demo
          ? await DemoAi.chat(analysis, message, lifestyle: lifestyle)
          : await ref
                .read(apiProvider)
                .chat(
                  analysis: analysis,
                  history: history,
                  message: message,
                  lifestyle: lifestyle,
                );
      if (!ref.mounted) return;
      state = state.copyWith(
        typing: false,
        messages: [
          ...state.messages,
          ChatMessage(role: ChatRole.bot, text: r.reply, tips: r.tips),
        ],
        quickReplies: r.quickReplies,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(typing: false, error: e.toString());
    }
  }
}

final chatProvider = NotifierProvider.autoDispose
    .family<ChatNotifier, ChatState, SkinAnalysis?>(ChatNotifier.new);
