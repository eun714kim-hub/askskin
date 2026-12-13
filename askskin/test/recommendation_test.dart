import 'package:askskin/data/skincare_catalog.dart';
import 'package:askskin/models/skin_analysis.dart';
import 'package:askskin/screens/products_screen.dart';
import 'package:askskin/screens/report_screen.dart';
import 'package:askskin/services/recommendation.dart';
import 'package:askskin/state/providers.dart';
import 'package:askskin/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

SkinAnalysis _analysis({
  Map<String, int> troubles = const {},
  String redness = '보통',
  String skinType = '지성',
}) => SkinAnalysis(
  faceDetected: true,
  score: 60,
  redness: redness,
  skinType: skinType,
  summary: '',
  troubles: [
    for (final e in troubles.entries)
      for (var i = 0; i < e.value; i++)
        Trouble(type: e.key, confidence: 0.9, area: '볼', note: '설명 $i'),
  ],
  careTips: const [],
);

List<String> _ids(Recommendation r) =>
    r.ingredients.map((p) => p.ingredient.id).toList();

final _vertical = find.byType(Scrollable).first;

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  test('좁쌀 여드름이 많은 지성 피부 → BHA가 1순위, BHA 제품 추천', () {
    final r = recommendFor(_analysis(troubles: {'면포성(좁쌀) 여드름': 6}));
    expect(_ids(r).first, 'bha');
    expect(
      r.products.any((p) => p.product.ingredients.contains('bha')),
      isTrue,
    );
    expect(r.ingredients.first.reasons.first, contains('좁쌀(면포) 여드름 6개'));
  });

  test('붉고 민감한 피부 → 진정 성분 우선, AHA는 조심할 성분', () {
    final r = recommendFor(
      _analysis(troubles: {'구진성 여드름': 3}, redness: '높음', skinType: '민감성'),
    );
    expect(_ids(r).take(3), containsAll(['centella', 'panthenol']));
    expect(r.avoid.map((i) => i.id), contains('aha'));
    // 조심할 성분이 든 AHA 토너는 추천되지 않음
    expect(
      r.products.map((p) => p.product.id),
      isNot(contains('cosrx_ahabha_toner')),
    );
  });

  test('좁쌀이 있어도 붉고 민감하면 고농도 각질 제거 제품은 빼고 안내한다', () {
    final r = recommendFor(
      _analysis(
        troubles: {'면포성(좁쌀) 여드름': 4, '구진성 여드름': 10},
        redness: '높음',
        skinType: '민감성',
      ),
    );
    expect(r.products.where((p) => p.product.strong), isEmpty);
    expect(r.notes.join(), contains('고농도 각질 제거 제품은 빼고'));
    // 같은 트러블이라도 지성·붉은기 보통이면 BHA 제품이 나온다
    final oily = recommendFor(
      _analysis(troubles: {'면포성(좁쌀) 여드름': 4, '구진성 여드름': 10}),
    );
    expect(oily.products.map((p) => p.product.id), contains('paulas_bha'));
  });

  test('농포·결절이 있으면 패치 추천 + 피부과 안내', () {
    final r = recommendFor(
      _analysis(troubles: {'농포성 여드름': 2, '화농성(결절성) 여드름': 1}),
    );
    expect(r.products.map((p) => p.product.id), contains('cosrx_patch'));
    expect(r.notes.join(), contains('피부과'));
  });

  test('트러블이 없으면 스팟 케어 제품은 빼고 기본 관리만', () {
    final r = recommendFor(_analysis(skinType: '건성', redness: '낮음'));
    expect(
      r.products.where((p) => p.product.category == ProductCategory.spot),
      isEmpty,
    );
    expect(_ids(r).take(2), containsAll(['ceramide', 'hyaluronic']));
  });

  test('카탈로그의 모든 제품 성분은 성분 사전에 있다', () {
    for (final p in kProducts) {
      for (final id in p.ingredients) {
        expect(kIngredients.containsKey(id), isTrue, reason: '${p.id}: $id');
      }
    }
  });

  test('판매처 검색 링크', () {
    expect(
      oliveYoungSearch('코스알엑스 BHA').toString(),
      'https://www.oliveyoung.co.kr/store/search/getSearchMain.do?query=%EC%BD%94%EC%8A%A4%EC%95%8C%EC%97%91%EC%8A%A4+BHA',
    );
    expect(
      googleShoppingSearch('a b').toString(),
      'https://www.google.com/search?tbm=shop&q=a+b',
    );
  });

  testWidgets('추천 화면: 성분을 펼치면 효과·주의점이 보이고 제품 카드가 그려진다', (t) async {
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ProductsScreen(analysis: _analysis(troubles: {'면포성(좁쌀) 여드름': 4})),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('🧪 지금 필요한 성분'), findsOneWidget);
    final bha = kIngredients['bha']!;
    expect(find.text(bha.effect), findsNothing);
    await t.tap(find.text(bha.name));
    await t.pumpAndSettle();
    expect(find.text(bha.effect), findsOneWidget);
    expect(find.textContaining('주의: '), findsOneWidget);

    await t.scrollUntilVisible(
      find.text('🛍 추천 제품'),
      300,
      scrollable: _vertical,
    );
    // 추천된 첫 제품 카드의 올리브영 버튼이 보인다
    final first = recommendFor(_analysis(troubles: {'면포성(좁쌀) 여드름': 4}))
        .products
        .first
        .product;
    final oy = find.byKey(ValueKey('oy_${first.id}'));
    await t.scrollUntilVisible(oy, 300, scrollable: _vertical);
    expect(find.text(first.name), findsOneWidget);
    expect(find.text('구글 쇼핑'), findsWidgets);
  });

  testWidgets('리포트: 트러블별 분석은 접혀 있다가 누르면 펼쳐진다', (t) async {
    _phone(t);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final entry = HistoryEntry(
      id: 'x',
      date: DateTime(2026, 12, 13),
      imagePath: 'not_found.jpg',
      analysis: _analysis(troubles: {'구진성 여드름': 3, '농포성 여드름': 2}),
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: buildTheme(),
          home: ReportScreen(entry: entry),
        ),
      ),
    );
    await t.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('lesion_list_toggle'));
    await t.scrollUntilVisible(toggle, 200, scrollable: _vertical);
    await t.pumpAndSettle();
    expect(find.textContaining('눌러서 펼치기'), findsOneWidget);
    expect(find.text('설명 0'), findsNothing);

    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(find.textContaining('눌러서 펼치기'), findsNothing);
    expect(find.text('설명 0'), findsWidgets);

    // 추천 카드 → 추천 화면
    final btn = find.textContaining('추천 제품');
    await t.scrollUntilVisible(btn, 300, scrollable: _vertical);
    await t.pumpAndSettle();
    await t.tap(btn);
    await t.pumpAndSettle();
    expect(find.text('맞춤 제품 추천'), findsOneWidget);
  });
}
