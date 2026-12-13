import '../models/daily.dart';
import 'pattern_analysis.dart';

/// 챗봇에 보낼 생활 기록 요약 (최근 7일 + 루틴 + 트러블 패턴).
/// 보낼 내용이 하나도 없으면 null.
Map<String, dynamic>? buildLifestyleContext({
  required Map<String, DailyLog> logs,
  required RoutineState routine,
  required PatternReport report,
  DateTime? now,
}) {
  final today = dayOf(now ?? DateTime.now());
  final days = <Map<String, dynamic>>[];
  for (var i = 0; i < 7; i++) {
    final d = today.subtract(Duration(days: i));
    final k = dayKey(d);
    final log = logs[k];
    final hasChecks = routine.checks.containsKey(k);
    if ((log == null || log.isEmpty) && !hasChecks) continue;
    final c = hasChecks ? routine.completion(d) : null;
    days.add({
      'date': i == 0 ? '$k (오늘)' : k,
      if (log?.sleepHours != null) 'sleep_hours': log!.sleepHours,
      if (log?.stress != null)
        'stress': '${kStressLabels[log!.stress! - 1]} (${log.stress}/5)',
      if (log?.period == true) 'period': true,
      if (log != null && log.diet.isNotEmpty)
        'diet': log.diet.map(dietLabel).toList(),
      if (c != null) 'routine_done': '${(c * 100).round()}%',
    });
  }

  final patterns = report.ready
      ? report.insights.where((i) => i.notable).take(4).map((i) {
          return '${i.sentence} (분석 ${i.nWith}회 vs ${i.nWithout}회 비교)';
        }).toList()
      : <String>[];

  if (days.isEmpty && patterns.isEmpty) return null;

  final sleeps = days
      .map((d) => d['sleep_hours'])
      .whereType<double>()
      .toList();

  return {
    'recent_days': days,
    if (sleeps.isNotEmpty)
      'avg_sleep_hours':
          double.parse((sleeps.reduce((a, b) => a + b) / sleeps.length)
              .toStringAsFixed(1)),
    'routine_steps': {
      for (final s in RoutineSlot.values)
        s.label: routine.steps[s]!.map((e) => e.name).toList(),
    },
    'routine_streak_days': routine.streak(today),
    if (patterns.isNotEmpty) 'trouble_patterns': patterns,
  };
}
