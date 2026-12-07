import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// AskSkin 로고 — 물방울 안의 옆얼굴 + 반짝임.
class AskSkinLogo extends StatelessWidget {
  const AskSkinLogo({super.key, this.size = 28, this.color = AppColors.ink});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _LogoPainter(color));
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset o(double x, double y) => Offset(x * s, y * s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, s * 0.045)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 물방울
    final c = o(0.46, 0.64);
    final r = s * 0.32;
    final drop = Path()
      ..moveTo(o(0.46, 0.04).dx, o(0.46, 0.04).dy)
      ..cubicTo(0.56 * s, 0.20 * s, 0.78 * s, 0.40 * s, 0.78 * s, 0.64 * s)
      ..arcTo(Rect.fromCircle(center: c, radius: r), 0, math.pi, false)
      ..cubicTo(0.14 * s, 0.40 * s, 0.36 * s, 0.20 * s, 0.46 * s, 0.04 * s);
    canvas.drawPath(drop, p);

    // 머리카락 라인
    final hair = Path()
      ..moveTo(0.55 * s, 0.30 * s)
      ..cubicTo(0.36 * s, 0.32 * s, 0.26 * s, 0.52 * s, 0.30 * s, 0.70 * s)
      ..quadraticBezierTo(0.33 * s, 0.82 * s, 0.42 * s, 0.90 * s);
    canvas.drawPath(hair, p);

    // 옆얼굴 프로필 (오른쪽을 바라봄)
    final face = Path()
      ..moveTo(0.55 * s, 0.30 * s)
      ..quadraticBezierTo(0.63 * s, 0.34 * s, 0.63 * s, 0.44 * s)
      ..quadraticBezierTo(0.64 * s, 0.48 * s, 0.69 * s, 0.53 * s)
      ..quadraticBezierTo(0.67 * s, 0.56 * s, 0.64 * s, 0.56 * s)
      ..quadraticBezierTo(0.67 * s, 0.59 * s, 0.64 * s, 0.61 * s)
      ..quadraticBezierTo(0.66 * s, 0.64 * s, 0.63 * s, 0.67 * s)
      ..quadraticBezierTo(0.62 * s, 0.72 * s, 0.56 * s, 0.73 * s)
      ..lineTo(0.56 * s, 0.93 * s);
    canvas.drawPath(face, p);

    // 감은 눈
    canvas.drawArc(
      Rect.fromCenter(
        center: o(0.555, 0.46),
        width: s * 0.08,
        height: s * 0.05,
      ),
      0.2,
      math.pi - 0.4,
      false,
      p,
    );

    // 반짝임
    final sc = o(0.90, 0.36);
    final a = s * 0.11, b = s * 0.025;
    final star = Path()
      ..moveTo(sc.dx, sc.dy - a)
      ..quadraticBezierTo(sc.dx + b, sc.dy - b, sc.dx + a, sc.dy)
      ..quadraticBezierTo(sc.dx + b, sc.dy + b, sc.dx, sc.dy + a)
      ..quadraticBezierTo(sc.dx - b, sc.dy + b, sc.dx - a, sc.dy)
      ..quadraticBezierTo(sc.dx - b, sc.dy - b, sc.dx, sc.dy - a)
      ..close();
    canvas.drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}

/// 잎사귀 사진 배경 (저해상도 원본을 살짝 블러 + 어두운 그라데이션으로 보케처럼 사용)
class LeafBackground extends StatelessWidget {
  const LeafBackground({super.key, required this.child, this.dim = 0.35});
  final Widget child;
  final double dim;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: 2.5,
            sigmaY: 2.5,
            tileMode: TileMode.clamp,
          ),
          child: Image.asset('assets/images/bg_leaf.png', fit: BoxFit.cover),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF0E1F15).withValues(alpha: dim + 0.15),
                const Color(0xFF0E1F15).withValues(alpha: dim),
                const Color(0xFF0B1A11).withValues(alpha: dim + 0.3),
              ],
              stops: const [0, 0.45, 1],
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

/// 반투명 유리 카드
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 26,
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: Material(
        color: Colors.white.withValues(alpha: 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    ),
  );
}

/// 상단 바: ← | 로고 + 타이틀 | 홈. [dark] 이면 잎사귀 배경 위 흰색 스타일.
class AskSkinTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AskSkinTopBar({
    super.key,
    this.title = 'AskSkin',
    this.showHome = true,
    this.actions,
    this.dark = false,
  });
  final String title;
  final bool showHome;
  final List<Widget>? actions;
  final bool dark;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final fg = dark ? Colors.white : AppColors.ink;
    return AppBar(
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      foregroundColor: fg,
      automaticallyImplyLeading: false,
      leading: canPop
          ? IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () => Navigator.of(context).maybePop(),
            )
          : null,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AskSkinLogo(size: 26, color: fg),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              color: fg,
              fontSize: 19,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
      actions: [
        ...?actions,
        if (showHome && canPop)
          IconButton(
            icon: const Icon(Icons.home_outlined),
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        const SizedBox(width: 4),
      ],
    );
  }
}

/// 크림 그라데이션 배경
class CreamBackground extends StatelessWidget {
  const CreamBackground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: kBgGradient),
    child: child,
  );
}

class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? AppColors.card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.line.withValues(alpha: 0.6)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF5A4E36).withValues(alpha: 0.07),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );
}

/// 추천 질문 칩 — 가운데 정렬된 둥근 버튼
class QuickReplyChip extends StatelessWidget {
  const QuickReplyChip({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.chip,
    shape: const StadiumBorder(side: BorderSide(color: AppColors.line)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
      ),
    ),
  );
}

class DisclaimerText extends StatelessWidget {
  const DisclaimerText({
    super.key,
    this.text = '본 결과는 의학적 진단이 아닙니다.',
    this.light = false,
  });
  final String text;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final c = light ? Colors.white70 : AppColors.inkSoft;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.info, size: 14, color: c),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: TextStyle(fontSize: 12, color: c)),
        ),
      ],
    );
  }
}

class CheckLine extends StatelessWidget {
  const CheckLine(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.check_circle, size: 18, color: AppColors.leaf),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 14.5, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

/// 삭제 확인 창. 사용자가 [삭제]를 누르면 true.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      content: Text(message, style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('취소', style: TextStyle(color: AppColors.inkSoft)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(
            '삭제',
            style: TextStyle(
              color: AppColors.warn,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
