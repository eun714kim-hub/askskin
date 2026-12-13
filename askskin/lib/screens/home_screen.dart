import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/daily.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'camera_screen.dart';

const _skyBlue = Color(0xFFCFE4F7);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onOpenHistory,
    required this.onOpenDaily,
  });
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenDaily;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider).value ?? [];
    final demo = ref.watch(settingsProvider.select((s) => s.demoMode));
    final latest = history.firstOrNull;
    final diff = history.length > 1
        ? latest!.analysis.score - history[1].analysis.score
        : null;

    return LeafBackground(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: AnimatedOpacity(
                        opacity: demo ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Text(
                            'DEMO',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: box.maxHeight * 0.06),
                    const Center(
                      child: AskSkinLogo(size: 104, color: Colors.white),
                    ),
                    const SizedBox(height: 10),
                    const Center(
                      child: Text(
                        'AskSkin',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 50,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.5,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        'AI가 만드는 더 건강한 피부 생활',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 16,
                        ),
                      ),
                    ),
                    SizedBox(height: box.maxHeight * 0.08),
                    const Text(
                      '오늘의 피부를',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const Text(
                      '알아보세요',
                      style: TextStyle(
                        color: _skyBlue,
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'AI 피부 상태 분석과 맞춤 케어',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 17,
                      ),
                    ),
                    SizedBox(height: box.maxHeight * 0.07),
                    _PrimaryPill(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CameraScreen()),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _TodayRoutineCard(onTap: onOpenDaily),
                    const SizedBox(height: 12),
                    GlassCard(
                      onTap: onOpenHistory,
                      padding: const EdgeInsets.fromLTRB(22, 20, 18, 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.bar_chart_rounded,
                                  color: Colors.white,
                                  size: 34,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  '피부 변화 기록',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (latest != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '최근 ${latest.analysis.score}점'
                                    '${diff == null || diff == 0 ? '' : ' · ${diff > 0 ? '▲' : '▼'} ${diff.abs()}'}'
                                    ' · 총 ${history.length}회',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.75,
                                      ),
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimaryPill extends StatelessWidget {
  const _PrimaryPill({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(40),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.25),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Material(
      shape: const StadiumBorder(),
      color: const Color(0xFFF4F4F2),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: const SizedBox(
          height: 66,
          child: Row(
            children: [
              Spacer(),
              Icon(Icons.photo_camera, color: Colors.black, size: 34),
              SizedBox(width: 14),
              Text(
                '피부 촬영 시작',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Spacer(),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.black54,
                size: 28,
              ),
              SizedBox(width: 20),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 홈: 오늘의 루틴 진행 상황
class _TodayRoutineCard extends ConsumerWidget {
  const _TodayRoutineCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routine = ref.watch(routineProvider);
    final today = dayOf(DateTime.now());
    final total = RoutineSlot.values.fold(
      0,
      (n, s) => n + routine.steps[s]!.length,
    );
    final done = (routine.completion(today) ?? 0) * total;
    final streak = routine.streak(today);
    final loggedToday = ref.watch(
      lifestyleProvider.select((m) => m.containsKey(dayKey(today))),
    );

    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(22, 18, 18, 18),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            height: 46,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: total == 0 ? 0 : done / total,
                  strokeWidth: 4,
                  color: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                ),
                const Icon(Icons.spa_rounded, color: Colors.white, size: 22),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '오늘의 루틴 ${done.round()}/$total',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (streak > 0) '🔥 $streak일 연속',
                    loggedToday ? '생활 기록 완료' : '생활 기록 남기기',
                  ].join(' · '),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: Colors.white,
            size: 30,
          ),
        ],
      ),
    );
  }
}