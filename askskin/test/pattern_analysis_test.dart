import 'package:askskin/models/daily.dart';
import 'package:askskin/models/skin_analysis.dart';
import 'package:askskin/services/pattern_analysis.dart';
import 'package:flutter_test/flutter_test.dart';

HistoryEntry _entry(DateTime d, int troubles, int score) => HistoryEntry(
  id: d.toIso8601String(),
  date: d,
  imagePath: '',
  analysis: SkinAnalysis(
    faceDetected: true,
    score: score,
    redness: '보통',
    skinType: '',
    summary: '',
    troubles: [
      for (var i = 0; i < troubles; i++)
        const Trouble(type: '여드름', confidence: 0.9, area: '볼'),
    ],
    careTips: const [],
  ),
);

void main() {
  test('수면이 짧은 날 트러블이 많으면 수면 패턴이 맨 위에 나온다', () {
    final base = DateTime(2026, 12, 1, 9);
    final logs = <String, DailyLog>{};
    final history = <HistoryEntry>[];
    // 4번 분석, 7일 간격 (윈도우가 겹치지 않도록)
    for (var i = 0; i < 4; i++) {
      final d = base.add(Duration(days: i * 7));
      final shortSleep = i.isEven;
      logs[dayKey(d)] = DailyLog(
        day: dayKey(d),
        sleepHours: shortSleep ? 4.5 : 8,
        stress: 2,
      );
      history.add(_entry(d, shortSleep ? 5 : 1, shortSleep ? 55 : 80));
    }
    final r = analyzePatterns(
      history: history,
      logs: logs,
      routine: RoutineState.empty,
    );
    expect(r.linked, 4);
    expect(r.ready, isTrue);
    final sleep = r.insights.first;
    expect(sleep.id, 'sleep');
    expect(sleep.troublesWith, 5);
    expect(sleep.troublesWithout, 1);
    expect(sleep.worse, isTrue);
    expect(sleep.sentence, contains('4.0개 많았어요'));
    // 스트레스는 모두 '보통 이하' 그룹이라 비교 불가 → 결과에 없음
    expect(r.insights.any((i) => i.id == 'stress'), isFalse);
  });

  test('분석 전날 기록도 3일 윈도우에 포함된다', () {
    final d = DateTime(2026, 12, 10, 20);
    final prev = d.subtract(const Duration(days: 2));
    final r = analyzePatterns(
      history: [_entry(d, 2, 70)],
      logs: {dayKey(prev): DailyLog(day: dayKey(prev), period: true)},
      routine: RoutineState.empty,
    );
    expect(r.linked, 1);
  });

  test('루틴 연속 일수와 인코딩 왕복', () {
    var s = const RoutineState(
      routines: [
        Routine(
          id: 'r1',
          name: '세안 루틴',
          notifId: 200,
          reminder: Reminder(enabled: true, minutes: 7 * 60 + 30),
          steps: [
            RoutineStep(id: 'a', name: '클렌저'),
            RoutineStep(id: 'b', name: '토너'),
          ],
        ),
        Routine(
          id: 'r2',
          name: '자기 전',
          notifId: 201,
          reminder: Reminder(enabled: false, minutes: 23 * 60),
          steps: [RoutineStep(id: 'c', name: '크림')],
        ),
      ],
      checks: {},
    );
    final today = DateTime(2026, 12, 13);
    Map<String, Set<String>> all() => {
      for (final r in s.routines) r.id: r.steps.map((e) => e.id).toSet(),
    };
    s = s.copyWith(
      checks: {
        dayKey(today.subtract(const Duration(days: 1))): all(),
        dayKey(today.subtract(const Duration(days: 2))): all(),
      },
    );
    expect(s.streak(today), 2);
    final back = RoutineState.decode(s.encode());
    expect(back.streak(today), 2);
    expect(back.completion(today), 0);
    expect(back.byId('r1')!.reminder.label, '오전 7:30');
    expect(back.sorted.map((r) => r.name), ['세안 루틴', '자기 전']);
    expect(back.nextNotifId, 202);
  });

  test('예전 아침·저녁 형식은 일반 루틴 두 개로 변환되고 체크 기록이 유지된다', () {
    const old =
        '{"steps":{"am":[{"id":"am_toner","name":"토너"}],'
        '"pm":[{"id":"pm_moist","name":"보습제"},{"id":"x","name":"ㅇㅇ"}]},'
        '"reminders":{"am":{"enabled":true,"minutes":450},'
        '"pm":{"enabled":false,"minutes":1320}},'
        '"checks":{"2026-12-12":{"am":["am_toner"],"pm":["pm_moist","x"]}}}';
    final s = RoutineState.decode(old);
    expect(s.routines.map((r) => r.name), ['아침 루틴', '저녁 루틴']);
    expect(s.byId('am')!.notifId, 101);
    expect(s.byId('am')!.reminder.label, '오전 7:30');
    expect(s.byId('pm')!.steps.map((e) => e.name), ['보습제', 'ㅇㅇ']);
    expect(s.completion(DateTime(2026, 12, 12)), 1);
    // 새 형식으로 저장 후 다시 읽어도 같다
    final back = RoutineState.decode(s.encode());
    expect(back.routines, hasLength(2));
    expect(back.completion(DateTime(2026, 12, 12)), 1);
  });
}
