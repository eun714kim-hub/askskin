/// 성분 사전 + 추천 후보 제품 목록 (앱에 내장된 큐레이션 데이터).
///
/// - 제품은 국내에서 구하기 쉬운 대표 제품만, 핵심 성분 위주로 정리했습니다.
/// - 가격·재고·전성분은 바뀔 수 있어 판매처 검색 링크로 연결합니다.
/// - 광고·제휴가 아닌 성분 기준 추천입니다.
library;

class Ingredient {
  final String id;
  final String name; // 한국어 이름
  final String alias; // 영문/다른 이름
  final String effect; // 어떤 도움이 되는지
  final String caution; // 사용 시 주의
  final String searchKeyword; // 성분으로 제품 찾기 검색어

  const Ingredient({
    required this.id,
    required this.name,
    required this.alias,
    required this.effect,
    required this.caution,
    required this.searchKeyword,
  });
}

enum ProductCategory {
  cleanser('클렌저'),
  toner('토너·각질케어'),
  serum('세럼·앰플'),
  cream('크림·보습'),
  spot('스팟 케어'),
  sunscreen('선크림');

  const ProductCategory(this.label);
  final String label;
}

class Product {
  final String id;
  final String brand;
  final String name;
  final ProductCategory category;
  final List<String> ingredients; // Ingredient.id
  final String point; // 한 줄 특징

  /// 고농도 각질 제거·활성 성분 제품 (붉거나 민감한 상태에선 추천하지 않음)
  final bool strong;

  const Product({
    required this.id,
    required this.brand,
    required this.name,
    required this.category,
    required this.ingredients,
    required this.point,
    this.strong = false,
  });

  String get fullName => '$brand $name';
}

const kIngredients = <String, Ingredient>{
  'bha': Ingredient(
    id: 'bha',
    name: '살리실산(BHA)',
    alias: 'Salicylic Acid · 베타인살리실레이트 · LHA',
    effect: '기름에 녹는 각질 제거 성분이라 모공 속 피지·각질을 풀어 줘 좁쌀(면포) 여드름과 블랙헤드에 좋아요.',
    caution: '처음엔 주 2~3회부터. 건조·따가움이 있으면 횟수를 줄이고, 다른 산 성분과 겹쳐 쓰지 마세요.',
    searchKeyword: 'BHA 토너',
  ),
  'aha': Ingredient(
    id: 'aha',
    name: 'AHA (글리콜산·젖산)',
    alias: 'Glycolic Acid · Lactic Acid',
    effect: '피부 표면의 묵은 각질을 녹여 결을 매끄럽게 하고 칙칙함을 줄여 줘요.',
    caution: '자외선에 예민해지니 낮에는 선크림 필수. 염증이 심하거나 붉을 땐 쉬어 주세요.',
    searchKeyword: 'AHA 각질',
  ),
  'niacinamide': Ingredient(
    id: 'niacinamide',
    name: '나이아신아마이드',
    alias: 'Niacinamide · 비타민 B3',
    effect: '피지 분비를 조절하고 염증·붉은기를 가라앉히며, 여드름 뒤 남는 자국(색소침착) 완화에 도움을 줘요.',
    caution: '고농도(10% 이상)는 사람에 따라 따끔거리거나 붉어질 수 있어요.',
    searchKeyword: '나이아신아마이드 세럼',
  ),
  'zinc': Ingredient(
    id: 'zinc',
    name: '징크(아연)',
    alias: 'Zinc PCA · Zinc',
    effect: '피지를 조절하고 피부를 진정시켜 번들거림과 트러블 관리에 도움을 줘요.',
    caution: '대체로 순하지만 건성 피부는 건조함을 느낄 수 있어요.',
    searchKeyword: '징크 피지 조절',
  ),
  'azelaic': Ingredient(
    id: 'azelaic',
    name: '아젤라산',
    alias: 'Azelaic Acid',
    effect: '여드름균과 염증을 줄이고 붉은기·여드름 자국을 옅게 하는 데 도움을 줘요. 각질 제거 효과도 순한 편이에요.',
    caution: '처음 바를 때 따끔거릴 수 있어요. 소량부터 시작하세요.',
    searchKeyword: '아젤라익애씨드',
  ),
  'centella': Ingredient(
    id: 'centella',
    name: '병풀(시카)',
    alias: 'Centella Asiatica · 마데카소사이드',
    effect: '자극받고 붉어진 피부를 진정시키고 손상된 피부 장벽 회복을 도와 염증성 트러블 관리에 좋아요.',
    caution: '대부분 순하지만 국화과 식물 알레르기가 있다면 패치 테스트를 해 보세요.',
    searchKeyword: '시카 크림',
  ),
  'heartleaf': Ingredient(
    id: 'heartleaf',
    name: '어성초',
    alias: 'Houttuynia Cordata · Heartleaf',
    effect: '피부를 진정시키고 피지·트러블 관리에 도움을 주는 식물 성분이에요.',
    caution: '대체로 순한 편이에요.',
    searchKeyword: '어성초 토너',
  ),
  'panthenol': Ingredient(
    id: 'panthenol',
    name: '판테놀',
    alias: 'Panthenol · 비타민 B5',
    effect: '수분을 붙잡고 자극받은 피부를 빠르게 진정·회복시켜 줘요.',
    caution: '자극이 거의 없는 성분이에요.',
    searchKeyword: '판테놀 크림',
  ),
  'ceramide': Ingredient(
    id: 'ceramide',
    name: '세라마이드',
    alias: 'Ceramide',
    effect: '피부 장벽을 채워 수분이 빠져나가지 않게 하고, 건조·민감해진 피부를 튼튼하게 해 줘요.',
    caution: '자극이 거의 없는 성분이에요. 지성 피부는 가벼운 제형을 고르세요.',
    searchKeyword: '세라마이드 크림',
  ),
  'hyaluronic': Ingredient(
    id: 'hyaluronic',
    name: '히알루론산',
    alias: 'Hyaluronic Acid · 소듐하이알루로네이트',
    effect: '수분을 끌어당겨 속건조를 채워 줘요. 각질 제거 성분을 쓸 때 함께 쓰면 건조함이 덜해요.',
    caution: '건조한 환경에선 위에 크림을 덧발라 수분을 잠가 주세요.',
    searchKeyword: '히알루론산 세럼',
  ),
  'hydrocolloid': Ingredient(
    id: 'hydrocolloid',
    name: '하이드로콜로이드',
    alias: 'Hydrocolloid (여드름 패치)',
    effect: '고름·진물을 흡수하고 손이 닿지 않게 덮어 줘서 농포성 여드름을 짜지 않고 관리할 수 있어요.',
    caution: '깨끗이 세안 후 물기를 말리고 붙이세요. 하루 1~2번 교체해요.',
    searchKeyword: '여드름 패치',
  ),
  'benzoyl': Ingredient(
    id: 'benzoyl',
    name: '벤조일퍼옥사이드',
    alias: 'Benzoyl Peroxide (일반의약품)',
    effect: '여드름균을 줄이는 대표적인 성분으로 염증성 여드름에 쓰여요.',
    caution:
        '국내에서는 약국에서 파는 일반의약품이에요. 건조·자극이 생길 수 있고 옷·수건이 탈색될 수 있어요. 약사와 상담하세요.',
    searchKeyword: '',
  ),
  'teatree': Ingredient(
    id: 'teatree',
    name: '티트리',
    alias: 'Tea Tree Oil',
    effect: '항균·진정 효과가 있어 트러블 케어 제품에 자주 쓰여요.',
    caution: '원액(오일)을 그대로 바르면 자극이 커요. 제품에 들어간 형태로 쓰세요.',
    searchKeyword: '티트리 트러블',
  ),
  'mineralspf': Ingredient(
    id: 'mineralspf',
    name: '무기자차(징크옥사이드·티타늄디옥사이드)',
    alias: 'Zinc Oxide · Titanium Dioxide',
    effect: '자극이 적은 자외선 차단 성분이에요. 자외선은 여드름 자국을 진하게 만들어 매일 바르는 게 중요해요.',
    caution: '백탁이 있을 수 있어요. 저녁엔 꼼꼼히 세안해 주세요.',
    searchKeyword: '무기자차 선크림',
  ),
  'lowph': Ingredient(
    id: 'lowph',
    name: '약산성 세정',
    alias: 'Low pH Cleanser',
    effect: '피부 본래 pH와 비슷해 세안 후 당김과 장벽 손상을 줄여 줘요.',
    caution: '하루 2번이면 충분해요. 과한 세안은 오히려 트러블을 키워요.',
    searchKeyword: '약산성 클렌저',
  ),
};

const kProducts = <Product>[
  // 클렌저
  Product(
    id: 'cosrx_lowph',
    brand: '코스알엑스',
    name: '로우 pH 굿모닝 젤 클렌저',
    category: ProductCategory.cleanser,
    ingredients: ['lowph', 'bha', 'teatree'],
    point: '약산성 젤 클렌저. 순한 BHA·티트리가 들어 있어 지성·트러블 피부 데일리용',
  ),
  Product(
    id: 'lrp_toleriane_cleanser',
    brand: '라로슈포제',
    name: '똘러리앙 하이드레이팅 젠틀 클렌저',
    category: ProductCategory.cleanser,
    ingredients: ['ceramide', 'niacinamide'],
    point: '거품이 적은 크림 타입 저자극 클렌저. 건성·민감 피부용',
  ),
  Product(
    id: 'beplain_mungbean',
    brand: '비플레인',
    name: '녹두 약산성 클렌징폼',
    category: ProductCategory.cleanser,
    ingredients: ['lowph'],
    point: '부드러운 거품의 약산성 폼. 무난한 데일리 세안용',
  ),
  // 토너·각질
  Product(
    id: 'paulas_bha',
    brand: '폴라초이스',
    name: '스킨 퍼펙팅 2% BHA 리퀴드 엑스폴리언트',
    category: ProductCategory.toner,
    ingredients: ['bha'],
    point: '살리실산 2%. 좁쌀·블랙헤드 관리용 대표 BHA 각질 제거제',
    strong: true,
  ),
  Product(
    id: 'cosrx_bha_liquid',
    brand: '코스알엑스',
    name: 'BHA 블랙헤드 파워 리퀴드',
    category: ProductCategory.toner,
    ingredients: ['bha'],
    point: '베타인살리실레이트 기반 BHA. 코·T존 모공 관리',
    strong: true,
  ),
  Product(
    id: 'cosrx_ahabha_toner',
    brand: '코스알엑스',
    name: 'AHA/BHA 클래리파잉 트리트먼트 토너',
    category: ProductCategory.toner,
    ingredients: ['aha', 'bha'],
    point: '저농도 AHA·BHA 토너. 각질 케어 입문용',
    strong: true,
  ),
  Product(
    id: 'anua_heartleaf',
    brand: '아누아',
    name: '어성초 77 수딩 토너',
    category: ProductCategory.toner,
    ingredients: ['heartleaf'],
    point: '어성초 추출물 77%. 붉고 예민할 때 쓰는 진정 토너',
  ),
  // 세럼·앰플
  Product(
    id: 'ordinary_niacinamide',
    brand: '디오디너리',
    name: '나이아신아마이드 10% + 징크 1%',
    category: ProductCategory.serum,
    ingredients: ['niacinamide', 'zinc'],
    point: '피지 조절·트러블 자국 관리용 고농도 나이아신아마이드 세럼',
    strong: true,
  ),
  Product(
    id: 'ordinary_azelaic',
    brand: '디오디너리',
    name: '아젤라익 애씨드 서스펜션 10%',
    category: ProductCategory.serum,
    ingredients: ['azelaic'],
    point: '아젤라산 10%. 염증성 트러블과 붉은 자국 관리',
  ),
  Product(
    id: 'skin1004_centella',
    brand: '스킨1004',
    name: '마다가스카르 센텔라 앰플',
    category: ProductCategory.serum,
    ingredients: ['centella'],
    point: '병풀 추출물 앰플. 붉고 예민한 피부 진정용',
  ),
  Product(
    id: 'torriden_divein',
    brand: '토리든',
    name: '다이브인 저분자 히알루론산 세럼',
    category: ProductCategory.serum,
    ingredients: ['hyaluronic'],
    point: '가벼운 수분 세럼. 각질 케어로 건조할 때 함께 쓰기 좋아요',
  ),
  // 크림
  Product(
    id: 'lrp_cicaplast',
    brand: '라로슈포제',
    name: '시카플라스트 밤 B5+',
    category: ProductCategory.cream,
    ingredients: ['panthenol', 'centella'],
    point: '판테놀 5%·마데카소사이드. 자극받은 피부 진정·회복 크림',
  ),
  Product(
    id: 'centellian_madeca',
    brand: '센텔리안24',
    name: '마데카 크림',
    category: ProductCategory.cream,
    ingredients: ['centella'],
    point: '병풀 유효 성분(TECA) 크림. 붉은기·장벽 케어',
  ),
  Product(
    id: 'drg_redblemish',
    brand: '닥터지',
    name: '레드 블레미쉬 클리어 수딩 크림',
    category: ProductCategory.cream,
    ingredients: ['centella'],
    point: '가벼운 젤 크림 제형의 진정 크림. 지성·복합성도 부담 적음',
  ),
  Product(
    id: 'aestura_atobarrier',
    brand: '에스트라',
    name: '아토베리어365 크림',
    category: ProductCategory.cream,
    ingredients: ['ceramide'],
    point: '세라마이드 장벽 크림. 건조하고 당기는 피부용',
  ),
  Product(
    id: 'illiyoon_ceramide',
    brand: '일리윤',
    name: '세라마이드 아토 집중 크림',
    category: ProductCategory.cream,
    ingredients: ['ceramide'],
    point: '부담 없는 가격의 세라마이드 보습 크림',
  ),
  // 스팟
  Product(
    id: 'cosrx_patch',
    brand: '코스알엑스',
    name: '액네 핌플 마스터 패치',
    category: ProductCategory.spot,
    ingredients: ['hydrocolloid'],
    point: '하이드로콜로이드 여드름 패치. 고름 잡힌 트러블을 짜지 않고 보호',
  ),
  Product(
    id: 'lrp_effaclar_duo',
    brand: '라로슈포제',
    name: '에빠끌라 듀오+',
    category: ProductCategory.spot,
    ingredients: ['niacinamide', 'bha'],
    point: '나이아신아마이드·LHA. 트러블 부위와 자국 집중 케어',
  ),
  // 선크림
  Product(
    id: 'drg_greenmild',
    brand: '닥터지',
    name: '그린 마일드 업 선 플러스',
    category: ProductCategory.sunscreen,
    ingredients: ['mineralspf'],
    point: '무기자차 선크림. 예민·트러블 피부도 비교적 편하게',
  ),
];
