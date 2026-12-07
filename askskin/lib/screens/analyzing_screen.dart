import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/image_prep.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'report_screen.dart';

/// 이미지 전처리 → 분석 요청 → 이력 저장 → 리포트 이동
class AnalyzingScreen extends ConsumerStatefulWidget {
  const AnalyzingScreen({super.key, required this.imagePath});
  final String imagePath;

  @override
  ConsumerState<AnalyzingScreen> createState() => _AnalyzingScreenState();
}

class _AnalyzingScreenState extends ConsumerState<AnalyzingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);
  String _step = '이미지를 최적화하고 있어요';
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _error = null;
      _step = '이미지를 최적화하고 있어요';
    });
    try {
      final path = await prepareImage(widget.imagePath);
      if (!mounted) return;
      setState(() => _step = '여드름을 찾아 하나씩 분석하고 있어요');
      final analysis = await ref.read(analyzerProvider)(path);
      if (!mounted) return;
      if (!analysis.faceDetected) {
        setState(
          () => _error = '얼굴 또는 피부 부위를 인식하지 못했어요.\n가이드에 맞춰 밝은 곳에서 다시 촬영해 주세요.',
        );
        return;
      }
      setState(() => _step = '리포트를 준비하고 있어요');
      final entry = await ref
          .read(historyProvider.notifier)
          .add(path, analysis);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ReportScreen(entry: entry)),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AskSkinTopBar(title: '피부 분석', dark: true),
      extendBodyBehindAppBar: true,
      body: LeafBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 72, 28, 24),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 3 / 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              File(widget.imagePath),
                              fit: BoxFit.cover,
                            ),
                            if (_error == null)
                              AnimatedBuilder(
                                animation: _scan,
                                builder: (_, _) => CustomPaint(
                                  painter: _ScanPainter(_scan.value),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                if (_error == null) ...[
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _step,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '10초 정도 걸려요 · 위치 탐지 → 유형 분류',
                    style: TextStyle(color: Colors.white70),
                  ),
                ] else ...[
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 34,
                    color: AppColors.warn,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('돌아가기'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _run,
                          child: const Text('다시 시도'),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanPainter extends CustomPainter {
  _ScanPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.forestDeep.withValues(alpha: 0.18),
    );
    final y = size.height * (0.08 + 0.84 * t);
    final band = Rect.fromLTWH(0, y - 40, size.width, 80);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0),
            const Color(0xFFBFE3C8).withValues(alpha: 0.45),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
    canvas.drawLine(
      Offset(16, y),
      Offset(size.width - 16, y),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(_ScanPainter old) => old.t != t;
}
