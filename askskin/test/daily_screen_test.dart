import 'package:askskin/models/daily.dart';
import 'package:askskin/screens/daily_screen.dart';
import 'package:askskin/screens/pattern_screen.dart';
import 'package:askskin/services/pattern_analysis.dart';
import 'package:askskin/state/providers.dart';
import 'package:askskin/theme.dart';
import 'package:askskin/widgets/reminder_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _prefs([RoutineState? routine]) async {
  SharedPreferences.setMockInitialValues({
    if (routine != null) 'routine_v1': routine.encode(),
  });
  return SharedPreferences.getInstance();
}

const _sample = RoutineState(
  routines: [
    Routine(
      id: 'night',
      name: '자기 전 케어',
      notifId: 200,
      reminder: Reminder(enabled: false, minutes: 22 * 60),
      steps: [
        RoutineStep(id: 'n1', name: '클렌징'),
        RoutineStep(id: 'n2', name: '수분크림'),
      ],
    ),
    Routine(
      id: 'wake',
      name: '출근 전',
      notifId: 201,
      reminder: Reminder(enabled: false, minutes: 7 * 60),
      steps: [RoutineStep(id: 'w1', name: '선크림')],
    ),
  ],
  checks: {},
);

Widget _app(SharedPreferences prefs, Widget home, {List extra = const []}) =>
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        reminderPermissionProvider.overrideWithValue(() async => true),
        ...extra,
      ],
      child: MaterialApp(theme: buildTheme(), home: home),
    );

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('데일리 케어: 루틴은 알림 시간 순으로 나오고 체크·생활 기록이 저장된다', (t) async {
    _phone(t);
    final prefs = await _prefs(_sample);
    await t.pumpWidget(_app(prefs, const DailyScreen()));
    await t.pumpAndSettle();

    // 루틴 탭에는 오늘 루틴만 보인다 (날짜 이동 없음)
    expect(find.text('내 루틴'), findsOneWidget);
    expect(find.text('생활 기록'), findsNothing);
    expect(find.textContaining('오늘 · '), findsOneWidget);
    expect(find.byTooltip('이전 날'), findsNothing);
    // 오전 7시 루틴이 오후 10시 루틴보다 위에
    expect(
      t.getTopLeft(find.text('출근 전')).dy,
      lessThan(t.getTopLeft(find.text('자기 전 케어')).dy),
    );

    await t.ensureVisible(find.text('클렌징'));
    await t.pumpAndSettle();
    await t.tap(find.text('클렌징'));
    await t.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    expect(prefs.getString('routine_v1'), contains('"night":["n1"]'));

    // 생활 기록 탭으로 전환하면 루틴은 사라지고 생활 기록이 보인다
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    await t.tap(find.text('📝 생활 기록'));
    await t.pumpAndSettle();
    expect(find.text('생활 기록'), findsOneWidget);
    expect(find.text('내 루틴'), findsNothing);
    expect(find.text('아직 기록이 없어요. 항목을 고르면 바로 저장돼요.'), findsOneWidget);

    // 식단 태그 + 스트레스
    await t.scrollUntilVisible(find.text('4'), 200);
    await t.pumpAndSettle();
    await t.tap(find.text('4'));
    await t.ensureVisible(find.text('유제품'));
    await t.pumpAndSettle();
    await t.tap(find.text('유제품'));
    await t.pumpAndSettle();
    expect(prefs.getString('lifestyle_v1'), contains('dairy'));
    expect(find.text('높음'), findsOneWidget);
    expect(find.text('자동 저장됨 · 바꾸면 바로 반영돼요.'), findsOneWidget);

    // 어제를 고르면 어제 기록(빈 상태)이 보이고, 오늘로 돌아오면 그대로
    final today = dayOf(DateTime.now());
    final yKey = dayKey(today.subtract(const Duration(days: 1)));
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    await t.tap(find.byKey(ValueKey('log_day_$yKey')));
    await t.pumpAndSettle();
    expect(find.text('아직 기록이 없어요. 항목을 고르면 바로 저장돼요.'), findsOneWidget);
    await t.tap(find.byKey(ValueKey('log_day_${dayKey(today)}')));
    await t.pumpAndSettle();
    expect(find.text('자동 저장됨 · 바꾸면 바로 반영돼요.'), findsOneWidget);
    await t.scrollUntilVisible(find.text('트러블 패턴'), 200);

    // 다시 루틴 탭으로 돌아가면 체크가 유지된다
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    await t.tap(find.text('✅ 루틴'));
    await t.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('케어 카드에서 루틴 알림 시간을 바꾸면 알림이 켜지고 저장된다', (t) async {
    _phone(t);
    final prefs = await _prefs(_sample);
    await t.pumpWidget(_app(prefs, const DailyScreen()));
    await t.pumpAndSettle();

    final chip = find.byKey(const ValueKey('reminder_time_night'));
    await t.ensureVisible(chip);
    await t.pumpAndSettle();
    expect(find.text('오후 10:00'), findsOneWidget);
    await t.tap(chip);
    await t.pumpAndSettle();

    // 키보드 입력 모드로 바꿔 오후 9:30 입력
    await t.tap(find.byIcon(Icons.keyboard_outlined));
    await t.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), '9');
    await t.enterText(fields.at(1), '30');
    await t.tap(find.text('확인'));
    await t.pumpAndSettle();

    expect(find.text('오후 9:30'), findsOneWidget);
    expect(
      prefs.getString('routine_v1'),
      contains('"reminder":{"enabled":true,"minutes":1290}'),
    );
  });

  testWidgets('새 루틴 만들기 → 상세에서 단계 추가 → 케어 탭에 표시 → 삭제', (t) async {
    _phone(t);
    final prefs = await _prefs();
    await t.pumpWidget(_app(prefs, const DailyScreen()));
    await t.pumpAndSettle();
    expect(find.text('아직 루틴이 없어요'), findsOneWidget);

    await t.tap(find.text('새 루틴'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '주말 팩');
    await t.tap(find.text('만들기'));
    await t.pumpAndSettle();

    // 상세 화면: 상세 단계 추가
    expect(find.text('아래에서 상세 단계를 추가해 보세요'), findsOneWidget);
    await t.enterText(find.byType(TextField), '시트 마스크');
    await t.tap(find.byTooltip('단계 추가'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '수분 크림');
    await t.tap(find.byTooltip('단계 추가'));
    await t.pumpAndSettle();
    expect(find.text('단계 2개 · 길게 눌러 순서 변경'), findsOneWidget);
    await t.tap(find.byTooltip('삭제').last);
    await t.pumpAndSettle();
    expect(find.text('수분 크림'), findsNothing);

    // 돌아가면 케어 탭 카드에 보인다
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await t.pumpAndSettle();
    expect(find.text('주말 팩'), findsOneWidget);
    expect(find.text('시트 마스크'), findsOneWidget);
    expect(find.text('0 / 1'), findsOneWidget);

    // 다시 들어가서 루틴 삭제
    await t.tap(find.text('주말 팩'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('루틴 삭제'));
    await t.pumpAndSettle();
    await t.tap(find.text('삭제'));
    await t.pumpAndSettle();
    expect(find.text('아직 루틴이 없어요'), findsOneWidget);
    expect(prefs.getString('routine_v1'), contains('"routines":[]'));
  });

  testWidgets('패턴 화면: 인사이트 카드가 그려진다', (t) async {
    _phone(t);
    final prefs = await _prefs();
    const report = PatternReport(
      analyses: 6,
      linked: 5,
      insights: [
        FactorInsight(
          id: 'sleep',
          name: '수면',
          when: '수면이 6시간 미만일 때',
          withLabel: '6시간 미만',
          withoutLabel: '6시간 이상',
          nWith: 3,
          nWithout: 2,
          troublesWith: 4.3,
          troublesWithout: 1.5,
          scoreWith: 58,
          scoreWithout: 79,
        ),
        FactorInsight(
          id: 'diet_water',
          name: '물 충분히',
          when: '물을 충분히 마셨을 때',
          withLabel: '물 충분히 O',
          withoutLabel: '물 충분히 X',
          nWith: 2,
          nWithout: 3,
          troublesWith: 1,
          troublesWithout: 3,
          scoreWith: 80,
          scoreWithout: 64,
        ),
      ],
    );
    await t.pumpWidget(
      _app(
        prefs,
        const PatternScreen(),
        extra: [patternProvider.overrideWithValue(report)],
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('수면이 6시간 미만일 때 트러블이 평균 2.8개 많았어요'), findsOneWidget);
    expect(find.text('물을 충분히 마셨을 때 트러블이 평균 2.0개 적었어요'), findsOneWidget);
  });
}
