import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/skin_analysis.dart';
import '../services/api_service.dart';
import '../services/history_store.dart';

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
    try {
      final r = demo
          ? await DemoAi.chat(analysis, message)
          : await ref
                .read(apiProvider)
                .chat(analysis: analysis, history: history, message: message);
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
