import '../data/skincare_catalog.dart';
import '../models/skin_analysis.dart';

/// 추천 성분 1개 + 왜 추천하는지
class IngredientPick {
  final Ingredient ingredient;
  final double score;
  final List<String> reasons;
  const IngredientPick(this.ingredient, this.score, this.reasons);
}

class ProductPick {
  final Product product;
  final double score;

  /// 이 제품에 들어 있는 추천 성분들
  final List<Ingredient> matched;
  const ProductPick(this.product, this.score, this.matched);
}

class Recommendation {
  final List<IngredientPick> ingredients; // 점수 높은 순
  final List<ProductPick> products; // 카테고리 순
  final List<Ingredient> avoid; // 지금은 조심할 성분
  final List<String> notes; // 꼭 알아야 할 안내 (피부과 권유 등)

  const Recommendation({
    required this.ingredients,
    required this.products,
    required this.avoid,
    required this.notes,
  });
}

/// 진단 결과로 성분·제품을 고릅니다 (규칙 기반, 기기 안에서 계산)
Recommendation recommendFor(SkinAnalysis a) {
  final score = <String, double>{};
  final reasons = <String, List<String>>{};
  void add(String id, double v, [String? why]) {
    score[id] = (score[id] ?? 0) + v;
    if (why != null && v > 0) {
      final l = reasons.putIfAbsent(id, () => []);
      if (!l.contains(why)) l.add(why);
    }
  }

  final notes = <String>[];
  int count(bool Function(String) test) =>
      a.troubles.where((t) => test(t.type)).length;

  final comedone = count((t) => t.contains('면포') || t.contains('좁쌀'));
  final papule = count((t) => t.contains('구진'));
  final pustule = count((t) => t.contains('농포'));
  final nodule = count((t) => t.contains('결절') || t.contains('화농'));

  if (comedone > 0) {
    final why = '좁쌀(면포) 여드름 $comedone개';
    add('bha', 3, why);
    add('niacinamide', 1, why);
    add('aha', 1, why);
  }
  if (papule > 0) {
    final why = '붉은 구진성 여드름 $papule개';
    add('centella', 2, why);
    add('niacinamide', 2, why);
    add('azelaic', 2, why);
    add('heartleaf', 1, why);
    add('bha', 1, why);
  }
  if (pustule > 0) {
    final why = '고름 잡힌 농포성 여드름 $pustule개';
    add('hydrocolloid', 3, why);
    add('azelaic', 1, why);
    add('centella', 1, why);
  }
  if (nodule > 0) {
    final why = '깊은 화농성(결절성) 여드름 $nodule개';
    add('centella', 2, why);
    add('panthenol', 1, why);
    add('hydrocolloid', 1, why);
    notes.add('화농성(결절성) 여드름이 보여요. 흉터가 남기 쉬워 제품만으로는 한계가 있으니 피부과 진료를 먼저 권해요.');
  }
  if (pustule + papule + nodule >= 5) {
    notes.add('염증성 트러블이 많아요. 약국의 벤조일퍼옥사이드 등 일반의약품이나 피부과 처방이 더 효과적일 수 있어요.');
  }

  switch (a.redness) {
    case '높음':
      const why = '붉은기가 높음';
      add('centella', 2, why);
      add('panthenol', 2, why);
      add('ceramide', 1, why);
      add('azelaic', 1, why);
      add('aha', -2);
      add('bha', -1);
    case '보통':
      add('centella', 1, '붉은기 보통');
  }

  final type = a.skinType;
  if (type.contains('지성')) {
    const why = '지성 피부';
    add('bha', 1, why);
    add('niacinamide', 1, why);
    add('zinc', 1.5, why);
    add('heartleaf', 1, why);
    add('lowph', 1, why);
  } else if (type.contains('건성')) {
    const why = '건성 피부';
    add('ceramide', 2.5, why);
    add('hyaluronic', 2, why);
    add('panthenol', 1, why);
    add('aha', -1);
    add('bha', -1);
    add('zinc', -1);
  } else if (type.contains('민감')) {
    const why = '민감성 피부';
    add('panthenol', 2, why);
    add('centella', 1, why);
    add('ceramide', 1.5, why);
    add('aha', -2);
    add('bha', -1);
    add('teatree', -1);
  } else if (type.contains('복합')) {
    const why = '복합성 피부';
    add('bha', 1, why);
    add('hyaluronic', 1, why);
    add('niacinamide', 0.5, why);
  } else {
    add('hyaluronic', 1, '기본 수분 관리');
  }

  // 공통: 세안·보습·자외선 차단은 기본
  add('mineralspf', 1.5, '트러블 자국이 짙어지지 않게 매일 자외선 차단');
  add('lowph', 0.5, '자극 적은 세안');
  add('ceramide', 0.5, '장벽 보습');

  final picks = [
    for (final e in score.entries)
      if (e.value > 0 && kIngredients[e.key] != null)
        IngredientPick(kIngredients[e.key]!, e.value, reasons[e.key] ?? []),
  ]..sort((x, y) => y.score.compareTo(x.score));

  final avoid = [
    for (final e in score.entries)
      if (e.value < 0 && kIngredients[e.key] != null) kIngredients[e.key]!,
  ];

  // 붉거나 민감한 상태에선 고농도 각질 제거·활성 제품은 빼고 순한 제품만
  final gentleOnly = a.redness == '높음' || type.contains('민감');
  var skippedStrong = false;

  // 제품 점수 = 들어 있는 추천 성분 점수 합 (조심할 성분이 있으면 크게 감점)
  final scored = <ProductPick>[];
  for (final p in kProducts) {
    if (gentleOnly && p.strong) {
      skippedStrong =
          skippedStrong || p.ingredients.any((id) => (score[id] ?? 0) > 0);
      continue;
    }
    var s = 0.0;
    final matched = <Ingredient>[];
    for (final id in p.ingredients) {
      final v = score[id] ?? 0;
      if (v < 0) s += v * 2;
      if (v > 0) {
        s += v;
        matched.add(kIngredients[id]!);
      }
    }
    if (s > 0 && matched.isNotEmpty) scored.add(ProductPick(p, s, matched));
  }

  // 카테고리마다 최대 2개, 카테고리 순서대로
  final products = <ProductPick>[];
  for (final c in ProductCategory.values) {
    final inCat = scored.where((x) => x.product.category == c).toList()
      ..sort((x, y) => y.score.compareTo(x.score));
    // 스팟 케어는 트러블이 있을 때만
    if (c == ProductCategory.spot && a.troubles.isEmpty) continue;
    products.addAll(inCat.take(2));
  }

  if (skippedStrong) {
    notes.add(
      '지금은 붉고 예민한 상태라 고농도 각질 제거 제품은 빼고 순한 제품 위주로 골랐어요. 진정된 뒤 저농도부터 시작해 보세요.',
    );
  }

  return Recommendation(
    ingredients: picks,
    products: products,
    avoid: avoid,
    notes: notes,
  );
}

/// 판매처 검색 링크
Uri oliveYoungSearch(String q) => Uri.https(
  'www.oliveyoung.co.kr',
  '/store/search/getSearchMain.do',
  {'query': q},
);

Uri googleShoppingSearch(String q) =>
    Uri.https('www.google.com', '/search', {'tbm': 'shop', 'q': q});
