import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';
import 'chat_screen.dart';
import 'daily_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

/// 하단 탭(홈 · 케어 · 기록 · 챗봇 · 설정)을 가진 메인 화면
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});
  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;
  final _visited = <int>{0}; // 탭은 처음 열 때 생성 (챗봇이 앱 시작 시 서버를 호출하지 않도록)

  @override
  void initState() {
    super.initState();
    // 실제 AI 모드면 서버를 미리 깨워 둡니다 (Render 무료 등급 콜드 스타트 대비)
    if (!ref.read(settingsProvider).demoMode) {
      ref.read(apiProvider).wakeUp();
    }
    // 저장된 루틴 알림을 다시 예약 (시간대 변경·앱 업데이트 대비)
    ref.read(routineProvider.notifier).rescheduleAll().catchError((_) {});
  }

  void _go(int i) => setState(() {
    _index = i;
    _visited.add(i);
  });

  @override
  Widget build(BuildContext context) {
    final latest = ref.watch(historyProvider).value?.firstOrNull;
    final pages = <Widget>[
      HomeScreen(onOpenHistory: () => _go(2), onOpenDaily: () => _go(1)),
      const DailyScreen(),
      const HistoryScreen(),
      ChatScreen(analysis: latest?.analysis),
      const SettingsScreen(),
    ];
    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF0E1F15),
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < pages.length; i++)
            _visited.contains(i) ? pages[i] : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _GlassNavBar(index: _index, onTap: _go),
    );
  }
}

class _GlassNavBar extends StatelessWidget {
  const _GlassNavBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_rounded, Icons.home_outlined, '홈'),
    (Icons.spa_rounded, Icons.spa_outlined, '케어'),
    (Icons.bar_chart_rounded, Icons.bar_chart_rounded, '기록'),
    (Icons.chat_bubble_rounded, Icons.chat_bubble_outline_rounded, '챗봇'),
    (Icons.settings_rounded, Icons.settings_outlined, '설정'),
  ];

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF16281D).withValues(alpha: 0.72),
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 70,
              child: Row(
                children: [
                  for (var i = 0; i < _items.length; i++)
                    Expanded(
                      child: InkResponse(
                        onTap: () => onTap(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              i == index ? _items[i].$1 : _items[i].$2,
                              color: i == index ? Colors.white : Colors.white70,
                              size: 27,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _items[i].$3,
                              style: TextStyle(
                                color: i == index
                                    ? Colors.white
                                    : Colors.white70,
                                fontSize: 12.5,
                                fontWeight: i == index
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 5),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: i == index ? 36 : 0,
                              height: 3,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
