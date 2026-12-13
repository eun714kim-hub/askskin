import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/demo_seed.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final _url = TextEditingController(
    text: ref.read(settingsProvider).serverUrl,
  );

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _saveUrl() async {
    FocusScope.of(context).unfocus();
    await ref
        .read(settingsProvider.notifier)
        .update(serverUrl: _url.text, demoMode: false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('서버 주소를 저장하고 실제 AI 모드로 전환했어요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final count = ref.watch(historyProvider).value?.length ?? 0;
    const label = TextStyle(
      color: Colors.white,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    );
    final sub = TextStyle(
      color: Colors.white.withValues(alpha: 0.7),
      fontSize: 13,
      height: 1.4,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LeafBackground(
        dim: 0.5,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
            children: [
              const Text(
                '설정',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('데모 모드', style: label),
                          const SizedBox(height: 4),
                          Text('서버 없이 샘플 분석·답변으로 체험합니다.', style: sub),
                        ],
                      ),
                    ),
                    Switch(
                      value: s.demoMode,
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppColors.moss,
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .update(demoMode: v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('AI 서버 주소', style: label),
                    const SizedBox(height: 4),
                    Text(
                      '에뮬레이터: http://10.0.2.2:8000\n실기기: http://<PC IP>:8000',
                      style: sub,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _url,
                      keyboardType: TextInputType.url,
                      style: const TextStyle(color: Colors.white),
                      onSubmitted: (_) => _saveUrl(),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: 0.2),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        suffixIcon: IconButton(
                          icon: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                          ),
                          onPressed: _saveUrl,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(child: Text('저장된 진단 기록', style: label)),
                        Text('$count회', style: sub.copyWith(fontSize: 15)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        backgroundColor: Colors.transparent,
                        foregroundColor: const Color(0xFFFFB4A6),
                        side: BorderSide(
                          color: const Color(0xFFFFB4A6).withValues(alpha: 0.6),
                        ),
                      ),
                      onPressed: count == 0
                          ? null
                          : () async {
                              final ok = await confirmDelete(
                                context,
                                title: '전체 기록 삭제',
                                message:
                                    '저장된 진단 기록 $count개와 사진을 모두 삭제할까요?\n삭제한 기록은 되돌릴 수 없어요.',
                              );
                              if (!ok) return;
                              await ref.read(historyProvider.notifier).clear();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('모든 기록을 삭제했어요.'),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: const Text('전체 기록 삭제'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _DemoSeedCard(label: label, sub: sub),
              const SizedBox(height: 28),
              const DisclaimerText(text: kDisclaimer, light: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// 발표·시연용 샘플 데이터 넣기 / 지우기
class _DemoSeedCard extends ConsumerStatefulWidget {
  const _DemoSeedCard({required this.label, required this.sub});
  final TextStyle label, sub;

  @override
  ConsumerState<_DemoSeedCard> createState() => _DemoSeedCardState();
}

class _DemoSeedCardState extends ConsumerState<_DemoSeedCard> {
  bool _busy = false;

  Future<void> _run(bool seeded) async {
    setState(() => _busy = true);
    final notifier = ref.read(demoSeedProvider.notifier);
    try {
      if (seeded) {
        await notifier.remove();
      } else {
        await notifier.insert();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          seeded
              ? '시연 데이터를 지웠어요. 직접 남긴 기록은 그대로예요.'
              : '시연 데이터를 넣었어요. 케어 → 생활 기록에서 트러블 패턴을 확인해 보세요.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seeded = ref.watch(demoSeedProvider);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('시연 데이터', style: widget.label),
          const SizedBox(height: 6),
          Text(
            seeded
                ? '최근 20일 생활 기록과 피부 분석 10회가 들어가 있어요. 발표가 끝나면 지워 주세요.'
                : '최근 20일 생활 기록과 피부 분석 10회를 넣어 트러블 패턴을 바로 보여 줘요. '
                      '직접 남긴 생활 기록은 덮어쓰지 않아요.',
            style: widget.sub,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('demo_seed_button'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
            ),
            onPressed: _busy ? null : () => _run(seeded),
            icon: Icon(
              seeded
                  ? Icons.layers_clear_outlined
                  : Icons.auto_awesome_outlined,
            ),
            label: Text(seeded ? '시연 데이터 지우기' : '시연 데이터 넣기'),
          ),
        ],
      ),
    );
  }
}
