import 'package:askskin/models/daily.dart';
import 'package:askskin/screens/daily_screen.dart';
import 'package:askskin/screens/pattern_screen.dart';
import 'package:askskin/screens/routine_edit_screen.dart';
import 'package:askskin/services/pattern_analysis.dart';
import 'package:askskin/state/providers.dart';
import 'package:askskin/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _app(SharedPreferences prefs, Widget home, {List extra = const []}) =>
    ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs), ...extra],
      child: MaterialApp(theme: buildTheme(), home: home),
    );

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('데일리 케어: 루틴 체크와 생활 기록이 저장된다', (t) async {
    _phone(t);
    final prefs = await _prefs();
    await t.pumpWidget(_app(prefs, const DailyScreen()));
    await t.pumpAndSettle();

    expect(find.text('스킨케어 루틴'), findsOneWidget);
    expect(find.text('생활 기록'), findsOneWidget);

    // 아침 루틴 첫 단계 체크
    await t.tap(find.text('☀️ 아침'));
    await t.pump();
    await t.tap(find.text('약산성 클렌저로 세안'));
    await t.pumpAndSettle();
    expect(find.text('1 / 4'), findsOneWidget);
    expect(prefs.getString('routine_v1'), contains('am_cleanse'));

    // 식단 태그 + 스트레스
    await t.ensureVisible(find.text('4'));
    await t.pumpAndSettle();
    await t.tap(find.text('4'));
    await t.ensureVisible(find.text('유제품'));
    await t.pumpAndSettle();
    await t.tap(find.text('유제품'));
    await t.pumpAndSettle();
    expect(prefs.getString('lifestyle_v1'), contains('dairy'));
    expect(find.text('높음'), findsOneWidget);

    await t.scrollUntilVisible(find.text('트러블 패턴'), 200);
    expect(find.textContaining('0 / 4회'), findsOneWidget);
  });

  testWidgets('루틴 편집: 단계 추가·삭제', (t) async {
    _phone(t);
    final prefs = await _prefs();
    await t.pumpWidget(
      _app(prefs, const RoutineEditScreen(initialSlot: RoutineSlot.evening)),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '레티놀 세럼');
    await t.tap(find.byTooltip('단계 추가'));
    await t.pumpAndSettle();
    expect(find.text('레티놀 세럼'), findsOneWidget);
    expect(find.text('단계 5개 · 길게 눌러 순서 변경'), findsOneWidget);
    await t.tap(find.byTooltip('삭제').first);
    await t.pumpAndSettle();
    expect(find.text('메이크업·선크림 클렌징'), findsNothing);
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
