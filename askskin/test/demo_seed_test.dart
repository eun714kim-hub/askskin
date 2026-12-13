import 'package:askskin/models/daily.dart';
import 'package:askskin/services/demo_seed.dart';
import 'package:askskin/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 14, 15);
  final yesterday = dayKey(DateTime(2026, 12, 13));

  Future<ProviderContainer> container() async {
    // 사용자가 어제 직접 남긴 기록 1개 + 기존 분석 없음
    SharedPreferences.setMockInitialValues({
      'lifestyle_v1': '[{"day":"$yesterday","sleep":8.0}]',
    });
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    await c.read(historyProvider.future);
    return c;
  }

  test('시연 데이터를 넣으면 트러블 패턴이 바로 나오고, 지우면 원래대로', () async {
    final c = await container();
    expect(c.read(patternProvider).ready, isFalse);

    await c.read(demoSeedProvider.notifier).insert(now: now);
    expect(c.read(demoSeedProvider), isTrue);

    final history = c.read(historyProvider).value!;
    expect(history, hasLength(10));
    expect(history.first.date.isBefore(DateTime(2026, 12, 14)), isTrue);

    final logs = c.read(lifestyleProvider);
    expect(logs, hasLength(20));
    expect(logs[dayKey(DateTime(2026, 12, 14))], isNull); // 오늘은 비워 둠
    expect(logs[yesterday]!.sleepHours, 8.0); // 직접 쓴 기록 보존
    expect(logs[yesterday]!.stress, isNull);

    final report = c.read(patternProvider);
    expect(report.ready, isTrue);
    expect(report.linked, 10);
    final ids = report.insights.map((i) => i.id).toList();
    expect(ids, containsAll(['sleep', 'stress', 'period']));
    final sleep = report.insights.firstWhere((i) => i.id == 'sleep');
    expect(sleep.worse, isTrue); // 잠이 부족할 때 트러블이 더 많음
    expect(report.insights.where((i) => i.notable), isNotEmpty);

    // 두 번 눌러도 중복으로 들어가지 않음
    await c.read(demoSeedProvider.notifier).insert(now: now);
    expect(c.read(historyProvider).value, hasLength(10));

    await c.read(demoSeedProvider.notifier).remove();
    expect(c.read(demoSeedProvider), isFalse);
    expect(c.read(historyProvider).value, isEmpty);
    expect(c.read(lifestyleProvider).keys, [yesterday]);

    // 다시 읽어도(앱 재시작) 남아 있지 않음
    final prefs = c.read(sharedPrefsProvider);
    expect(prefs.getString('demo_seed_v1'), isNull);
    expect(prefs.getStringList('history_v1'), isEmpty);
  });
}
