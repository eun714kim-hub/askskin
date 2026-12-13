import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/pattern_analysis.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'daily_screen.dart' show CardTitle;

/// 생활 기록 × 피부 분석 패턴 상세
class PatternScreen extends ConsumerWidget {
  const PatternScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(patternProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const AskSkinTopBar(title: '트러블 패턴', dark: true),
      body: LeafBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 64, 20, 32),
            children: [
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CardTitle('어떻게 분석하나요?'),
                    const SizedBox(height: 8),
                    Text(
                      '피부 분석마다 그날과 전날·전전날(총 $kLookbackDays일)의 생활 기록을 묶어, '
                      '요인이 있었던 때와 없었던 때의 평균 트러블 개수를 비교해요.\n'
                      '지금까지 분석 ${report.analyses}회 중 ${report.linked}회가 생활 기록과 연결됐어요.',
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.55,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (!report.ready)
                _Empty(
                  '생활 기록이 있는 날의 피부 분석이 '
                  '${PatternReport.minLinked}회 이상 필요해요. '
                  '(현재 ${report.linked}회)\n\n'
                  '데일리 케어 탭에서 수면·스트레스·식단을 기록하고, '
                  '며칠 간격으로 피부를 촬영해 보세요.',
                )
              else if (report.insights.isEmpty)
                const _Empty(
                  '비교할 만큼 기록이 나뉘지 않았어요.\n'
                  '같은 요인이 "있던 날"과 "없던 날"의 분석이 각각 2회 이상 필요해요.',
                )
              else
                for (final i in report.insights)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _InsightCard(i),
                  ),
              const SizedBox(height: 8),
              const DisclaimerText(
                text: '함께 나타난 경향일 뿐, 원인을 뜻하지는 않아요. 기록이 쌓일수록 정확해져요.',
                light: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => GlassCard(
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, height: 1.6),
    ),
  );
}

class _InsightCard extends StatelessWidget {
  const _InsightCard(this.i);
  final FactorInsight i;

  @override
  Widget build(BuildContext context) {
    final maxV = [
      i.troublesWith,
      i.troublesWithout,
      1.0,
    ].reduce((a, b) => a > b ? a : b);

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: CardTitle(i.name)),
              if (i.notable)
                Icon(
                  i.worse
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                  color: Colors.white,
                  size: 22,
                  semanticLabel: i.worse ? '트러블 증가' : '트러블 감소',
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            i.sentence,
            style: const TextStyle(color: Colors.white, height: 1.45),
          ),
          const SizedBox(height: 14),
          const Text(
            '평균 트러블 개수',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(height: 8),
          _BarRow(
            label: i.withLabel,
            value: i.troublesWith,
            max: maxV,
            n: i.nWith,
            score: i.scoreWith,
          ),
          const SizedBox(height: 8),
          _BarRow(
            label: i.withoutLabel,
            value: i.troublesWithout,
            max: maxV,
            n: i.nWithout,
            score: i.scoreWithout,
          ),
        ],
      ),
    );
  }
}

/// 라벨 | 막대 | 값 — 두 막대는 같은 색, 라벨로 구분합니다.
class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.max,
    required this.n,
    required this.score,
  });
  final String label;
  final double value, max, score;
  final int n;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '$label: 평균 트러블 ${value.toStringAsFixed(1)}개, '
        '평균 점수 ${score.round()}점, 분석 $n회',
    excludeSemantics: true,
    child: Row(
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            maxLines: 2,
            style: const TextStyle(color: Colors.white, fontSize: 12.5),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) => Stack(
              children: [
                Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Container(
                  height: 12,
                  width: box.maxWidth * (value / max).clamp(0.0, 1.0),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 92,
          child: Text(
            '${value.toStringAsFixed(1)}개 · ${score.round()}점\n분석 $n회',
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11.5,
              height: 1.3,
            ),
          ),
        ),
      ],
    ),
  );
}
