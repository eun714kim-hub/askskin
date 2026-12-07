import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
              const SizedBox(height: 28),
              const DisclaimerText(text: kDisclaimer, light: true),
            ],
          ),
        ),
      ),
    );
  }
}
