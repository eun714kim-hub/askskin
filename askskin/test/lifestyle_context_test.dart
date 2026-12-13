import 'package:askskin/models/daily.dart';
import 'package:askskin/services/api_service.dart';
import 'package:askskin/services/lifestyle_context.dart';
import 'package:askskin/services/pattern_analysis.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const empty = PatternReport(analyses: 0, linked: 0, insights: []);
  final now = DateTime(2026, 12, 13, 10);

  test('기록이 없으면 null', () {
    expect(
      buildLifestyleContext(
        logs: const {},
        routine: RoutineState.empty,
        report: empty,
        now: now,
      ),
      isNull,
    );
  });

  test('최근 7일 기록만 요약하고 라벨로 변환한다', () {
    final logs = {
      '2026-12-13': const DailyLog(
        day: '2026-12-13',
        sleepHours: 5,
        stress: 4,
        diet: {'dairy'},
      ),
      '2026-12-11': const DailyLog(
        day: '2026-12-11',
        sleepHours: 6,
        period: true,
      ),
      '2026-12-01': const DailyLog(day: '2026-12-01', sleepHours: 9), // 7일 밖
    };
    final ctx = buildLifestyleContext(
      logs: logs,
      routine: RoutineState.empty,
      report: empty,
      now: now,
    )!;
    final days = ctx['recent_days'] as List;
    expect(days, hasLength(2));
    expect(days.first['date'], '2026-12-13 (오늘)');
    expect(days.first['stress'], '높음 (4/5)');
    expect(days.first['diet'], ['유제품']);
    expect(days.last['period'], true);
    expect(ctx['avg_sleep_hours'], 5.5);
    expect(ctx.containsKey('trouble_patterns'), isFalse);
  });

  test('데모 챗봇이 생활 기록을 언급한다', () async {
    final reply = await DemoAi.chat(
      null,
      null,
      lifestyle: {
        'avg_sleep_hours': 5.0,
        'recent_days': [
          {'stress': '높음 (4/5)'},
        ],
      },
    );
    expect(reply.reply, contains('평균 수면이 5.0시간'));
    expect(reply.quickReplies, contains('내 생활 습관 어때?'));
  });
}
