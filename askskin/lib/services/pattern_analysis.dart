import '../models/daily.dart';
import '../models/skin_analysis.dart';

/// 한 요인에 대해 "해당하는 분석" vs "해당하지 않는 분석" 비교 결과
class FactorInsight {
  final String id;
  final String name; // 예: '수면'
  final String when; // 예: '수면이 6시간 미만일 때'
  final String withLabel; // 막대 라벨, 예: '6시간 미만'
  final String withoutLabel; // 예: '6시간 이상'
  final int nWith, nWithout;
  final double troublesWith, troublesWithout; // 평균 트러블 개수
  final double scoreWith, scoreWithout; // 평균 피부 점수

  const FactorInsight({
    required this.id,
    required this.name,
    required this.when,
    required this.withLabel,
    required this.withoutLabel,
    required this.nWith,
    required this.nWithout,
    required this.troublesWith,
    required this.troublesWithout,
    required this.scoreWith,
    required this.scoreWithout,
  });

  double get troubleDiff => troublesWith - troublesWithout;
  double get scoreDiff => scoreWith - scoreWithout;

  /// 트러블이 늘어나는 쪽(나쁜 신호)인지
  bool get worse => troubleDiff >= 0.5 || (troubleDiff > -0.5 && scoreDiff <= -5);

  /// 의미 있게 볼 만한 차이인지 (트러블 0.5개 이상 또는 점수 5점 이상)
  bool get notable => troubleDiff.abs() >= 0.5 || scoreDiff.abs() >= 5;

  String get sentence {
    if (troubleDiff.abs() >= 0.5) {
      return '$when 트러블이 평균 ${troubleDiff.abs().toStringAsFixed(1)}개 '
          '${troubleDiff > 0 ? '많았어요' : '적었어요'}';
    }
    if (scoreDiff.abs() >= 5) {
      return '$when 피부 점수가 평균 ${scoreDiff.abs().round()}점 '
          '${scoreDiff > 0 ? '높았어요' : '낮았어요'}';
    }
    return '$when와 아닐 때 뚜렷한 차이는 아직 없어요';
  }
}

class PatternReport {
  final int analyses; // 전체 분석 수
  final int linked; // 생활 기록과 연결된 분석 수
  final List<FactorInsight> insights; // 차이가 큰 순서
  const PatternReport({
    required this.analyses,
    required this.linked,
    required this.insights,
  });

  static const minLinked = 4; // 패턴을 보여주기 위한 최소 연결 분석 수
  static const minGroup = 2; // 비교 그룹별 최소 분석 수
  bool get ready => linked >= minLinked;
}

/// 생활 요인은 피부에 바로 나타나지 않으므로, 분석 당일과 그 전 2일(총 3일)을 봅니다.
const kLookbackDays = 3;

typedef _Classifier = bool? Function(List<DailyLog> logs, double? routine);

class _Factor {
  final String id, name, when, withLabel, withoutLabel;
  final _Classifier classify;
  const _Factor(
    this.id,
    this.name,
    this.when,
    this.withLabel,
    this.withoutLabel,
    this.classify,
  );
}

const _dietWhen = {
  'greasy': '기름진 음식을 먹은 뒤',
  'sweet': '단 음식을 먹은 뒤',
  'dairy': '유제품을 먹은 뒤',
  'spicy': '매운 음식을 먹은 뒤',
  'alcohol': '음주한 뒤',
  'late': '야식을 먹은 뒤',
  'water': '물을 충분히 마셨을 때',
  'veggie': '채소·과일을 챙겨 먹었을 때',
};

final _factors = <_Factor>[
  _Factor('sleep', '수면', '수면이 6시간 미만일 때', '6시간 미만', '6시간 이상', (
    logs,
    _,
  ) {
    final s = logs.map((l) => l.sleepHours).whereType<double>().toList();
    if (s.isEmpty) return null;
    return s.reduce((a, b) => a + b) / s.length < 6;
  }),
  _Factor('stress', '스트레스', '스트레스가 높을 때', '높음', '보통 이하', (logs, _) {
    final s = logs.map((l) => l.stress).whereType<int>().toList();
    if (s.isEmpty) return null;
    return s.reduce((a, b) => a > b ? a : b) >= 4;
  }),
  _Factor(
    'period',
    '생리 주기',
    '생리 기간일 때',
    '생리 기간',
    '그 외',
    (logs, _) => logs.isEmpty ? null : logs.any((l) => l.period),
  ),
  for (final t in kDietTags)
    _Factor(
      'diet_${t.$1}',
      t.$2,
      _dietWhen[t.$1] ?? '${t.$2} 기록이 있을 때',
      '${t.$2} O',
      '${t.$2} X',
      (logs, _) => logs.isEmpty ? null : logs.any((l) => l.diet.contains(t.$1)),
    ),
  _Factor(
    'routine',
    '루틴 실천',
    '루틴을 절반 이상 지켰을 때',
    '절반 이상',
    '절반 미만',
    (_, r) => r == null ? null : r >= 0.5,
  ),
];

PatternReport analyzePatterns({
  required List<HistoryEntry> history,
  required Map<String, DailyLog> logs,
  required RoutineState routine,
}) {
  final groups = {
    for (final f in _factors) f.id: (<SkinAnalysis>[], <SkinAnalysis>[]),
  };
  var linked = 0;
  var analyses = 0;

  for (final e in history) {
    if (!e.analysis.faceDetected) continue;
    analyses++;
    final day = dayOf(e.date);
    final window = <DailyLog>[];
    final completions = <double>[];
    for (var i = 0; i < kLookbackDays; i++) {
      final d = day.subtract(Duration(days: i));
      final log = logs[dayKey(d)];
      if (log != null && !log.isEmpty) window.add(log);
      // 체크 기록이 있는 날만 루틴 실천율로 셈 (앱을 안 쓴 날을 0%로 보지 않도록)
      if (routine.checks.containsKey(dayKey(d))) {
        final c = routine.completion(d);
        if (c != null) completions.add(c);
      }
    }
    final r = completions.isEmpty
        ? null
        : completions.reduce((a, b) => a + b) / completions.length;
    if (window.isEmpty && r == null) continue;
    linked++;
    for (final f in _factors) {
      final v = f.classify(window, r);
      if (v == null) continue;
      (v ? groups[f.id]!.$1 : groups[f.id]!.$2).add(e.analysis);
    }
  }

  double avg(List<SkinAnalysis> l, num Function(SkinAnalysis) f) =>
      l.isEmpty ? 0 : l.map(f).reduce((a, b) => a + b) / l.length;

  final insights = <FactorInsight>[];
  for (final f in _factors) {
    final (w, wo) = groups[f.id]!;
    if (w.length < PatternReport.minGroup ||
        wo.length < PatternReport.minGroup) {
      continue;
    }
    insights.add(
      FactorInsight(
        id: f.id,
        name: f.name,
        when: f.when,
        withLabel: f.withLabel,
        withoutLabel: f.withoutLabel,
        nWith: w.length,
        nWithout: wo.length,
        troublesWith: avg(w, (a) => a.troubles.length),
        troublesWithout: avg(wo, (a) => a.troubles.length),
        scoreWith: avg(w, (a) => a.score),
        scoreWithout: avg(wo, (a) => a.score),
      ),
    );
  }
  // 트러블 차이(점수 10점 = 트러블 1개로 환산)가 큰 순서
  double weight(FactorInsight i) =>
      i.troubleDiff.abs() + i.scoreDiff.abs() / 10;
  insights.sort((a, b) => weight(b).compareTo(weight(a)));

  return PatternReport(analyses: analyses, linked: linked, insights: insights);
}
