import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme.dart';
import 'analyzing_screen.dart';

/// 얼굴 윤곽 가이드 + 밝기/거리 안내가 있는 촬영 화면.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  List<CameraDescription> _cameras = [];
  CameraController? _controller;
  int _camIndex = 0;
  bool _flash = false;
  bool _busy = false;
  String? _error;
  double? _brightness; // 0~255 평균 휘도
  DateTime _lastSample = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  Future<void> _init() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() => _error = '사용 가능한 카메라가 없어요.');
        return;
      }
      final front = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _camIndex = front >= 0 ? front : 0;
      await _start();
    } catch (e) {
      setState(() => _error = '카메라를 시작할 수 없어요.\n권한을 확인해 주세요.');
    }
  }

  Future<void> _start() async {
    final old = _controller;
    _controller = null;
    if (mounted) setState(() {});
    await old?.dispose();
    final c = CameraController(
      _cameras[_camIndex],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isIOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.yuv420,
    );
    try {
      await c.initialize();
      await c.setFlashMode(FlashMode.off);
      _flash = false;
      await c.startImageStream(_sampleBrightness);
    } on CameraException catch (e) {
      if (mounted) {
        setState(() => _error = '카메라 오류: ${e.description ?? e.code}');
      }
      return;
    }
    if (!mounted) {
      await c.dispose();
      return;
    }
    setState(() {
      _controller = c;
      _error = null;
    });
  }

  /// 프리뷰 프레임을 0.5초마다 샘플링해 저조도 여부를 판단합니다.
  void _sampleBrightness(CameraImage img) {
    final now = DateTime.now();
    if (now.difference(_lastSample).inMilliseconds < 500) return;
    _lastSample = now;
    final bytes = img.planes.first.bytes;
    final isBgra = img.format.group == ImageFormatGroup.bgra8888;
    var sum = 0, n = 0;
    final step = isBgra ? 4 * 97 : 97;
    for (var i = isBgra ? 1 : 0; i < bytes.length; i += step) {
      sum += bytes[i];
      n++;
    }
    if (n == 0 || !mounted) return;
    setState(() => _brightness = sum / n);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller = null;
      c.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || _busy || !c.value.isInitialized) return;
    if ((_brightness ?? 255) < 45) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('조명이 어두워요'),
          content: const Text(
            '어두운 환경에서는 분석 정확도가 떨어질 수 있어요. 밝은 곳에서 다시 촬영하는 것을 권장해요.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('다시 촬영'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('그대로 촬영'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    setState(() => _busy = true);
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
      final file = await c.takePicture();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => AnalyzingScreen(imagePath: file.path),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('촬영에 실패했어요. 다시 시도해 주세요.')));
        setState(() => _busy = false);
        try {
          await c.startImageStream(_sampleBrightness);
        } catch (_) {}
      }
    }
  }

  Future<void> _gallery() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null || !mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => AnalyzingScreen(imagePath: x.path)),
    );
  }

  Future<void> _toggleFlash() async {
    final c = _controller;
    if (c == null) return;
    try {
      await c.setFlashMode(_flash ? FlashMode.off : FlashMode.torch);
      setState(() => _flash = !_flash);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('이 카메라는 플래시를 지원하지 않아요.')));
      }
    }
  }

  void _switch() {
    if (_cameras.length < 2) return;
    _camIndex = (_camIndex + 1) % _cameras.length;
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final b = _brightness;
    final (lightText, lightOk) = b == null
        ? ('밝기 확인 중', true)
        : b < 45
        ? ('조금 어두워요', false)
        : b > 225
        ? ('너무 밝아요', false)
        : ('밝기 충분해요', true);

    return Scaffold(
      backgroundColor: AppColors.forestDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (c != null && c.value.isInitialized)
            _FullPreview(controller: c)
          else
            Center(
              child: _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    )
                  : const CircularProgressIndicator(color: Colors.white54),
            ),
          // 얼굴 가이드 오버레이
          const IgnorePointer(child: CustomPaint(painter: _FaceGuidePainter())),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      IconButton(
                        color: Colors.white,
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const Expanded(
                        child: Text(
                          '피부 촬영',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        color: Colors.white,
                        icon: Icon(
                          _flash
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                        ),
                        onPressed: _toggleFlash,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '얼굴을 가이드 안에 맞춰주세요',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 28),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _Hint(
                          icon: Icons.wb_sunny_outlined,
                          text: lightText,
                          ok: lightOk,
                        ),
                      ),
                      Container(width: 1, height: 22, color: Colors.white24),
                      const Expanded(
                        child: _Hint(
                          icon: Icons.people_outline_rounded,
                          text: '30cm 거리',
                          ok: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.fromLTRB(36, 0, 36, 28),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        iconSize: 30,
                        color: Colors.white,
                        icon: const Icon(Icons.image_outlined),
                        onPressed: _gallery,
                      ),
                      GestureDetector(
                        onTap: _capture,
                        child: Container(
                          width: 82,
                          height: 82,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _busy ? Colors.white54 : AppColors.cream,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        iconSize: 30,
                        color: Colors.white,
                        icon: const Icon(Icons.cameraswitch_outlined),
                        onPressed: _switch,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FullPreview extends StatelessWidget {
  const _FullPreview({required this.controller});
  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final ar = controller.value.aspectRatio; // 가로/세로 (센서 기준)
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: 1000,
          height: 1000 * ar,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text, required this.ok});
  final IconData icon;
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? Colors.white : const Color(0xFFFFC46B);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(color: color, fontSize: 13.5)),
      ],
    );
  }
}

/// 상하단 어둡게 + 얼굴 타원 + 모서리 브래킷
class _FaceGuidePainter extends CustomPainter {
  const _FaceGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // 상/하단 그라데이션
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xB3122419),
            Color(0x00122419),
            Color(0x00122419),
            Color(0xCC122419),
          ],
          stops: [0, 0.25, 0.65, 1],
        ).createShader(rect),
    );

    final w = size.width * 0.66;
    final h = w * 1.36;
    final center = Offset(size.width / 2, size.height * 0.45);
    final oval = Rect.fromCenter(center: center, width: w, height: h);

    // 타원 바깥 살짝 어둡게
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect)
      ..addOval(oval);
    canvas.drawPath(outside, Paint()..color = const Color(0x33000000));

    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawOval(oval, stroke);

    // 모서리 브래킷
    final box = oval.inflate(26);
    const len = 26.0, r = 14.0;
    final br = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    void corner(Offset o, double sx, double sy) {
      final p = Path()
        ..moveTo(o.dx, o.dy + sy * len)
        ..lineTo(o.dx, o.dy + sy * r)
        ..quadraticBezierTo(o.dx, o.dy, o.dx + sx * r, o.dy)
        ..lineTo(o.dx + sx * len, o.dy);
      canvas.drawPath(p, br);
    }

    corner(box.topLeft, 1, 1);
    corner(box.topRight, -1, 1);
    corner(box.bottomLeft, 1, -1);
    corner(box.bottomRight, -1, -1);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
