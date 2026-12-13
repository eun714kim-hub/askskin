import 'dart:convert';

/// 날짜를 'yyyy-MM-dd' 키로 (기기 현지 시간 기준)
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

// ---------------- 스킨케어 루틴 ----------------

class RoutineStep {
  final String id;
  final String name;
  const RoutineStep({required this.id, required this.name});

  factory RoutineStep.fromJson(Map<String, dynamic> j) =>
      RoutineStep(id: j['id'] as String, name: j['name'] as String);
  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// 루틴 알림 설정 (분 단위: 0~1439)
class Reminder {
  final bool enabled;
  final int minutes;
  const Reminder({required this.enabled, required this.minutes});

  int get hour => minutes ~/ 60;
  int get minute => minutes % 60;
  String get label {
    final h = hour;
    final ampm = h < 12 ? '오전' : '오후';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$ampm $h12:${minute.toString().padLeft(2, '0')}';
  }

  Reminder copyWith({bool? enabled, int? minutes}) => Reminder(
    enabled: enabled ?? this.enabled,
    minutes: minutes ?? this.minutes,
  );

  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
    enabled: j['enabled'] as bool? ?? false,
    minutes: (j['minutes'] as num?)?.toInt() ?? 0,
  );
  Map<String, dynamic> toJson() => {'enabled': enabled, 'minutes': minutes};
}

/// 사용자가 만든 루틴 하나 (이름 · 알림 시간 · 상세 단계)
class Routine {
  final String id;
  final String name;

  /// 이 루틴의 알림 id (기기 알림 예약용)
  final int notifId;
  final Reminder reminder;
  final List<RoutineStep> steps;

  const Routine({
    required this.id,
    required this.name,
    required this.notifId,
    required this.reminder,
    this.steps = const [],
  });

  Routine copyWith({
    String? name,
    Reminder? reminder,
    List<RoutineStep>? steps,
  }) => Routine(
    id: id,
    name: name ?? this.name,
    notifId: notifId,
    reminder: reminder ?? this.reminder,
    steps: steps ?? this.steps,
  );

  factory Routine.fromJson(Map<String, dynamic> j) => Routine(
    id: j['id'] as String,
    name: j['name'] as String,
    notifId: (j['notif'] as num).toInt(),
    reminder: Reminder.fromJson(
      Map<String, dynamic>.from(j['reminder'] as Map),
    ),
    steps: ((j['steps'] as List?) ?? [])
        .map((e) => RoutineStep.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'notif': notifId,
    'reminder': reminder.toJson(),
    'steps': steps.map((e) => e.toJson()).toList(),
  };
}

class RoutineState {
  final List<Routine> routines;

  /// dayKey → 루틴 id → 완료한 단계 id
  final Map<String, Map<String, Set<String>>> checks;

  const RoutineState({required this.routines, required this.checks});

  static const empty = RoutineState(routines: [], checks: {});

  /// 알림 시간 순으로 정렬한 루틴 목록
  List<Routine> get sorted =>
      [...routines]
        ..sort((a, b) => a.reminder.minutes.compareTo(b.reminder.minutes));

  Routine? byId(String id) {
    for (final r in routines) {
      if (r.id == id) return r;
    }
    return null;
  }

  int get totalSteps => routines.fold(0, (n, r) => n + r.steps.length);

  Set<String> checked(DateTime day, String routineId) =>
      checks[dayKey(day)]?[routineId] ?? const {};

  /// 그날 전체 루틴 완료율 (0~1). 단계가 하나도 없으면 null.
  double? completion(DateTime day) {
    var total = 0, done = 0;
    for (final r in routines) {
      final ids = r.steps.map((s) => s.id).toSet();
      total += ids.length;
      done += checked(day, r.id).intersection(ids).length;
    }
    return total == 0 ? null : done / total;
  }

  /// 어제부터 거슬러 올라가며 모든 루틴을 끝낸 연속 일수
  /// (오늘을 이미 다 끝냈다면 오늘도 포함)
  int streak(DateTime today) {
    var n = completion(today) == 1 ? 1 : 0;
    var d = dayOf(today).subtract(const Duration(days: 1));
    while (completion(d) == 1) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// 새 루틴에 쓸 알림 id (기존 아침·저녁 알림 101·102와 겹치지 않게 200부터)
  int get nextNotifId =>
      routines.fold(199, (m, r) => r.notifId > m ? r.notifId : m) + 1;

  RoutineState copyWith({
    List<Routine>? routines,
    Map<String, Map<String, Set<String>>>? checks,
  }) => RoutineState(
    routines: routines ?? this.routines,
    checks: checks ?? this.checks,
  );

  String encode() => jsonEncode({
    'version': 2,
    'routines': routines.map((r) => r.toJson()).toList(),
    'checks': {
      for (final d in checks.entries)
        d.key: {for (final c in d.value.entries) c.key: c.value.toList()},
    },
  });

  factory RoutineState.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final ck = j['checks'] as Map<String, dynamic>? ?? {};
    final checks = {
      for (final d in ck.entries)
        d.key: {
          for (final c in (d.value as Map).entries)
            c.key as String: (c.value as List).cast<String>().toSet(),
        },
    };
    if (j['routines'] is List) {
      return RoutineState(
        routines: (j['routines'] as List)
            .map((e) => Routine.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        checks: checks,
      );
    }
    // 이전 형식(아침 'am' · 저녁 'pm' 고정) → 일반 루틴 두 개로 변환.
    // 루틴 id를 'am'/'pm'으로 두어 기존 체크 기록과 알림 id(101·102)를 그대로 이어 씁니다.
    final st = j['steps'] as Map<String, dynamic>? ?? {};
    final rm = j['reminders'] as Map<String, dynamic>? ?? {};
    Routine legacy(String code, String name, int notif, int minutes) => Routine(
      id: code,
      name: name,
      notifId: notif,
      reminder: rm[code] == null
          ? Reminder(enabled: false, minutes: minutes)
          : Reminder.fromJson(Map<String, dynamic>.from(rm[code] as Map)),
      steps: ((st[code] as List?) ?? [])
          .map((e) => RoutineStep.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
    return RoutineState(
      routines: [
        legacy('am', '아침 루틴', 101, 8 * 60),
        legacy('pm', '저녁 루틴', 102, 22 * 60),
      ],
      checks: checks,
    );
  }
}

// ---------------- 생활 기록 ----------------

/// 식단 태그: (id, 라벨)
const kDietTags = [
  ('greasy', '기름진 음식'),
  ('sweet', '단 음식'),
  ('dairy', '유제품'),
  ('spicy', '매운 음식'),
  ('alcohol', '음주'),
  ('late', '야식'),
  ('water', '물 충분히'),
  ('veggie', '채소·과일'),
];

String dietLabel(String id) =>
    kDietTags.firstWhere((t) => t.$1 == id, orElse: () => (id, id)).$2;

const kStressLabels = ['매우 낮음', '낮음', '보통', '높음', '매우 높음'];

class DailyLog {
  final String day; // dayKey
  final double? sleepHours;
  final int? stress; // 1~5
  final bool period;
  final Set<String> diet;

  const DailyLog({
    required this.day,
    this.sleepHours,
    this.stress,
    this.period = false,
    this.diet = const {},
  });

  bool get isEmpty =>
      sleepHours == null && stress == null && !period && diet.isEmpty;

  DailyLog copyWith({
    double? sleepHours,
    bool clearSleep = false,
    int? stress,
    bool clearStress = false,
    bool? period,
    Set<String>? diet,
  }) => DailyLog(
    day: day,
    sleepHours: clearSleep ? null : (sleepHours ?? this.sleepHours),
    stress: clearStress ? null : (stress ?? this.stress),
    period: period ?? this.period,
    diet: diet ?? this.diet,
  );

  factory DailyLog.fromJson(Map<String, dynamic> j) => DailyLog(
    day: j['day'] as String,
    sleepHours: (j['sleep'] as num?)?.toDouble(),
    stress: (j['stress'] as num?)?.toInt(),
    period: j['period'] as bool? ?? false,
    diet: ((j['diet'] as List?) ?? []).cast<String>().toSet(),
  );

  Map<String, dynamic> toJson() => {
    'day': day,
    if (sleepHours != null) 'sleep': sleepHours,
    if (stress != null) 'stress': stress,
    if (period) 'period': true,
    if (diet.isNotEmpty) 'diet': diet.toList(),
  };
}
