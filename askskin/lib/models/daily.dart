import 'dart:convert';

/// 날짜를 'yyyy-MM-dd' 키로 (기기 현지 시간 기준)
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

// ---------------- 스킨케어 루틴 ----------------

enum RoutineSlot {
  morning('am', '아침', '아침 루틴'),
  evening('pm', '저녁', '저녁 루틴');

  const RoutineSlot(this.code, this.label, this.title);
  final String code;
  final String label;
  final String title;
}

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

class RoutineState {
  final Map<RoutineSlot, List<RoutineStep>> steps;
  final Map<RoutineSlot, Reminder> reminders;

  /// dayKey → slot code → 완료한 단계 id
  final Map<String, Map<String, Set<String>>> checks;

  const RoutineState({
    required this.steps,
    required this.reminders,
    required this.checks,
  });

  Set<String> checked(DateTime day, RoutineSlot slot) =>
      checks[dayKey(day)]?[slot.code] ?? const {};

  /// 그날 루틴 완료율 (0~1). 단계가 하나도 없으면 null.
  double? completion(DateTime day) {
    var total = 0, done = 0;
    for (final slot in RoutineSlot.values) {
      final ids = steps[slot]!.map((s) => s.id).toSet();
      total += ids.length;
      done += checked(day, slot).intersection(ids).length;
    }
    return total == 0 ? null : done / total;
  }

  /// 어제부터 거슬러 올라가며 아침·저녁 루틴을 모두 끝낸 연속 일수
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

  RoutineState copyWith({
    Map<RoutineSlot, List<RoutineStep>>? steps,
    Map<RoutineSlot, Reminder>? reminders,
    Map<String, Map<String, Set<String>>>? checks,
  }) => RoutineState(
    steps: steps ?? this.steps,
    reminders: reminders ?? this.reminders,
    checks: checks ?? this.checks,
  );

  static final defaults = RoutineState(
    steps: {
      RoutineSlot.morning: const [
        RoutineStep(id: 'am_cleanse', name: '약산성 클렌저로 세안'),
        RoutineStep(id: 'am_toner', name: '토너'),
        RoutineStep(id: 'am_moist', name: '보습제'),
        RoutineStep(id: 'am_sun', name: '선크림'),
      ],
      RoutineSlot.evening: const [
        RoutineStep(id: 'pm_remove', name: '메이크업·선크림 클렌징'),
        RoutineStep(id: 'pm_cleanse', name: '2차 세안'),
        RoutineStep(id: 'pm_serum', name: '세럼·트러블 케어'),
        RoutineStep(id: 'pm_moist', name: '보습제'),
      ],
    },
    reminders: const {
      RoutineSlot.morning: Reminder(enabled: false, minutes: 8 * 60),
      RoutineSlot.evening: Reminder(enabled: false, minutes: 22 * 60),
    },
    checks: const {},
  );

  String encode() => jsonEncode({
    'steps': {
      for (final s in RoutineSlot.values)
        s.code: steps[s]!.map((e) => e.toJson()).toList(),
    },
    'reminders': {
      for (final s in RoutineSlot.values) s.code: reminders[s]!.toJson(),
    },
    'checks': {
      for (final d in checks.entries)
        d.key: {for (final c in d.value.entries) c.key: c.value.toList()},
    },
  });

  factory RoutineState.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final st = j['steps'] as Map<String, dynamic>? ?? {};
    final rm = j['reminders'] as Map<String, dynamic>? ?? {};
    final ck = j['checks'] as Map<String, dynamic>? ?? {};
    return RoutineState(
      steps: {
        for (final s in RoutineSlot.values)
          s: st[s.code] == null
              ? defaults.steps[s]!
              : (st[s.code] as List)
                    .map(
                      (e) => RoutineStep.fromJson(
                        Map<String, dynamic>.from(e as Map),
                      ),
                    )
                    .toList(),
      },
      reminders: {
        for (final s in RoutineSlot.values)
          s: rm[s.code] == null
              ? defaults.reminders[s]!
              : Reminder.fromJson(Map<String, dynamic>.from(rm[s.code] as Map)),
      },
      checks: {
        for (final d in ck.entries)
          d.key: {
            for (final c in (d.value as Map).entries)
              c.key as String: (c.value as List).cast<String>().toSet(),
          },
      },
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
