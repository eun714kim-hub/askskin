import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/skin_analysis.dart';
import '../services/recommendation.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'chat_screen.dart';
import 'products_screen.dart';

Color troubleColor(String type) {
  // Roboflow 클래스: comedone / papules / pustules / nodules
  if (type.contains('결절') || type.contains('화농')) {
    return const Color(0xFF9E2B3A); // 화농성(결절성) — 가장 진한 적색
  }
  if (type.contains('농포')) return const Color(0xFFD2553F); // 농포성 — 주황빛 적색
  if (type.contains('구진')) return const Color(0xFFE07A8A); // 구진성 — 분홍
  if (type.contains('좁쌀') || type.contains('면포')) {
    return AppColors.amber; // 면포성(좁쌀) — 노랑
  }
  if (type.contains('붉은') || type.contains('홍조')) {
    return const Color(0xFFE89AA5);
  }
  if (type.contains('색소')) return const Color(0xFF9A6B3F);
  return const Color(0xFF5B8BD6);
}

const _typeOrder = ['면포성(좁쌀) 여드름', '구진성 여드름', '농포성 여드름', '화농성(결절성) 여드름'];

const _typeInfo = {
  '면포성(좁쌀) 여드름': '모공에 피지·각질이 막힌 비염증성 여드름이에요. 저농도 BHA 등으로 각질·피지를 꾸준히 관리해 주세요.',
  '구진성 여드름': '고름 없이 붉게 솟은 초기 염증이에요. 손대지 말고 자극을 줄이며 진정·보습에 집중해 주세요.',
  '농포성 여드름': '가운데 고름이 잡힌 염증성 여드름이에요. 짜면 흉터가 남을 수 있으니 하이드로콜로이드 패치로 보호해 주세요.',
  '화농성(결절성) 여드름': '깊고 크게 부어오른 염증이에요. 흉터·색소침착 위험이 커서 피부과 전문의 상담을 권해요.',
};

String _shortType(String t) => t.replaceAll(' 여드름', '');

int _numberOf(List<Trouble> list, Trouble t) => t.id ?? list.indexOf(t) + 1;

class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, required this.entry});
  final HistoryEntry entry;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  ui.Image? _image;
  String? _filter; // null = 전체
  Trouble? _selected;
  bool _listOpen = false; // 트러블별 분석 목록 펼침 여부

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await File(widget.entry.imagePath).readAsBytes();
      final img = await decodeImageFromList(bytes);
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() => _image = img);
    } catch (_) {}
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(
      context,
      title: '리포트 삭제',
      message: '이 진단 기록과 사진을 삭제할까요?\n삭제한 기록은 되돌릴 수 없어요.',
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    await ref.read(historyProvider.notifier).remove(widget.entry);
    messenger.showSnackBar(const SnackBar(content: Text('기록을 삭제했어요.')));
  }

  void _open(Trouble t) {
    setState(() => _selected = t);
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _LesionSheet(
        image: _image,
        trouble: t,
        number: _numberOf(widget.entry.analysis.troubles, t),
      ),
    ).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.entry.analysis;
    final all = a.troubles;
    final counts = a.countsByType;
    final types = [
      ..._typeOrder.where(counts.containsKey),
      ...counts.keys.where((k) => !_typeOrder.contains(k)),
    ];
    final shown = _filter == null
        ? all
        : all.where((t) => t.type == _filter).toList();

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AskSkinTopBar(
        title: '피부 리포트',
        dark: true,
        actions: [
          IconButton(
            tooltip: '기록 삭제',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _delete,
          ),
        ],
      ),
      body: LeafBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 64, 20, 28),
            children: [
              _MarkedImage(
                path: widget.entry.imagePath,
                image: _image,
                troubles: all,
                visible: shown,
                selected: _selected,
                onTapTrouble: _open,
              ),
              const SizedBox(height: 8),
              if (all.isNotEmpty)
                Text(
                  '사진 속 상자를 누르면 트러블별 상세 분석을 볼 수 있어요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 12.5,
                  ),
                ),
              const SizedBox(height: 12),
              if (all.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _TypeChip(
                        label: '전체',
                        count: all.length,
                        color: Colors.white,
                        selected: _filter == null,
                        onTap: () => setState(() => _filter = null),
                      ),
                      for (final t in types)
                        _TypeChip(
                          label: _shortType(t),
                          count: counts[t]!,
                          color: troubleColor(t),
                          selected: _filter == t,
                          onTap: () => setState(() {
                            _filter = _filter == t ? null : t;
                            // 유형을 고르면 해당 목록을 바로 펼쳐 보여 줌
                            if (_filter != null) _listOpen = true;
                          }),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              _SummaryCard(analysis: a),
              const SizedBox(height: 14),
              if (all.isNotEmpty) ...[
                SoftCard(
                  padding: EdgeInsets.fromLTRB(16, 6, 8, _listOpen ? 8 : 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        key: const ValueKey('lesion_list_toggle'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _listOpen = !_listOpen),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _filter == null
                                          ? '트러블별 분석 (${all.length})'
                                          : '${_shortType(_filter!)} 여드름 (${shown.length})',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (!_listOpen) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        '${types.map((t) => '${_shortType(t)} ${counts[t]}').join(' · ')}  ·  눌러서 펼치기',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.inkSoft,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Icon(
                                _listOpen
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                color: AppColors.inkSoft,
                                size: 28,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_listOpen &&
                          _filter != null &&
                          _typeInfo[_filter] != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _typeInfo[_filter]!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.inkSoft,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (_listOpen) const SizedBox(height: 8),
                      if (_listOpen)
                        for (final t in shown)
                          _LesionTile(
                            image: _image,
                            trouble: t,
                            number: _numberOf(all, t),
                            onTap: () => _open(t),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (a.faceDetected) ...[
                _RecommendCard(analysis: a),
                const SizedBox(height: 14),
              ],
              if (a.careTips.isNotEmpty)
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '💡 추천 관리법',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final tip in a.careTips) CheckLine(tip),
                    ],
                  ),
                ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ChatScreen(analysis: a)),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('AI 챗봇에게 관리법 물어보기'),
              ),
              const SizedBox(height: 18),
              const DisclaimerText(text: kDisclaimer, light: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// 리포트 안의 짧은 추천 요약 → 누르면 맞춤 제품 추천 화면
class _RecommendCard extends StatelessWidget {
  const _RecommendCard({required this.analysis});
  final SkinAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final rec = recommendFor(analysis);
    final top = rec.ingredients.take(3).map((p) => p.ingredient.name).toList();
    void open() => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductsScreen(analysis: analysis)),
    );
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🛍 맞춤 성분 · 제품 추천',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            '지금 피부에 필요한 성분',
            style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in top)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.leaf.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.leaf.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    n,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: open,
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text('성분 설명 · 추천 제품 ${rec.products.length}개 보기'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Material(
      color: selected ? Colors.white : Colors.white.withValues(alpha: 0.12),
      shape: StadiumBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != '전체') ...[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                '$label $count',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.ink : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 원본 사진 + 트러블 번호 상자. 상자를 누르면 [onTapTrouble].
class _MarkedImage extends StatelessWidget {
  const _MarkedImage({
    required this.path,
    required this.image,
    required this.troubles,
    required this.visible,
    required this.selected,
    required this.onTapTrouble,
  });
  final String path;
  final ui.Image? image;
  final List<Trouble> troubles;
  final List<Trouble> visible;
  final Trouble? selected;
  final ValueChanged<Trouble> onTapTrouble;

  @override
  Widget build(BuildContext context) {
    final img = image;
    final ratio = img == null
        ? 3 / 4
        : (img.width / img.height).clamp(0.6, 1.4).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: AspectRatio(
        aspectRatio: ratio,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final painter = img == null
                ? null
                : _MarkerPainter(
                    all: troubles,
                    visible: visible,
                    selected: selected,
                    imageSize: Size(
                      img.width.toDouble(),
                      img.height.toDouble(),
                    ),
                  );
            return GestureDetector(
              onTapUp: painter == null
                  ? null
                  : (d) {
                      final t = painter.troubleAt(d.localPosition, size);
                      if (t != null) onTapTrouble(t);
                    },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(color: AppColors.sand),
                  ),
                  if (painter != null) CustomPaint(painter: painter),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 0~1000 정규화 bbox 를 화면 좌표로 변환해 번호 상자를 그립니다. (BoxFit.cover 고려)
class _MarkerPainter extends CustomPainter {
  _MarkerPainter({
    required this.all,
    required this.visible,
    required this.selected,
    required this.imageSize,
  });
  final List<Trouble> all;
  final List<Trouble> visible;
  final Trouble? selected;
  final Size imageSize;

  Rect? rectOf(Trouble t, Size size) {
    final b = t.bbox;
    if (b == null || b.length != 4) return null;
    final scale = math.max(
      size.width / imageSize.width,
      size.height / imageSize.height,
    );
    final dx = (size.width - imageSize.width * scale) / 2;
    final dy = (size.height - imageSize.height * scale) / 2;
    Offset map(double x, double y) => Offset(
      dx + x / 1000 * imageSize.width * scale,
      dy + y / 1000 * imageSize.height * scale,
    );
    final r = Rect.fromPoints(map(b[0], b[1]), map(b[2], b[3]));
    // 너무 작은 상자는 최소 크기로 키워서 보이게
    const minSide = 12.0;
    return Rect.fromCenter(
      center: r.center,
      width: math.max(r.width + 4, minSide),
      height: math.max(r.height + 4, minSide),
    );
  }

  Trouble? troubleAt(Offset p, Size size) {
    Trouble? best;
    var bestDist = double.infinity;
    for (final t in visible) {
      final r = rectOf(t, size);
      if (r == null) continue;
      final hit = r.inflate(10);
      if (!hit.contains(p)) continue;
      final d = (r.center - p).distance;
      if (d < bestDist) {
        bestDist = d;
        best = t;
      }
    }
    return best;
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final t in visible) {
      final r = rectOf(t, size);
      if (r == null) continue;
      final isSel = identical(t, selected);
      final c = troubleColor(t.type);
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(4));
      canvas.drawRRect(rr, Paint()..color = c.withValues(alpha: 0.22));
      if (isSel) {
        canvas.drawRRect(
          rr.inflate(3),
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      }
      canvas.drawRRect(
        rr,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSel ? 3 : 2,
      );

      // 번호 배지
      final tp = TextPainter(
        text: TextSpan(
          text: '${_numberOf(all, t)}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final bw = tp.width + 6, bh = tp.height + 1;
      var bx = r.left - 1;
      var by = r.top - bh - 1;
      if (by < 0) by = r.bottom + 1;
      bx = bx.clamp(0, size.width - bw).toDouble();
      final badge = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, by, bw, bh),
        const Radius.circular(3),
      );
      canvas.drawRRect(badge, Paint()..color = c);
      tp.paint(canvas, Offset(bx + 3, by + 0.5));
    }
  }

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.visible != visible || old.selected != selected;
}

/// 트러블 주변을 확대해 그리는 썸네일 (원본 ui.Image 의 일부를 잘라 그림)
class _CropView extends StatelessWidget {
  const _CropView({
    required this.image,
    required this.trouble,
    required this.size,
    this.radius = 12,
  });
  final ui.Image? image;
  final Trouble trouble;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: SizedBox.square(
      dimension: size,
      child: image == null || trouble.bbox == null
          ? const ColoredBox(color: AppColors.sand)
          : CustomPaint(painter: _CropPainter(image!, trouble)),
    ),
  );
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.image, this.trouble);
  final ui.Image image;
  final Trouble trouble;

  @override
  void paint(Canvas canvas, Size size) {
    final W = image.width.toDouble(), H = image.height.toDouble();
    final b = trouble.bbox!;
    final box = Rect.fromLTRB(
      b[0] / 1000 * W,
      b[1] / 1000 * H,
      b[2] / 1000 * W,
      b[3] / 1000 * H,
    );
    var side = math.max(box.width, box.height) * 2.6;
    side = math.max(side, math.min(W, H) * 0.06);
    side = math.min(side, math.min(W, H));
    var src = Rect.fromCenter(center: box.center, width: side, height: side);
    // 이미지 밖으로 나가지 않게 이동
    src = src.shift(
      Offset(
        src.left < 0 ? -src.left : (src.right > W ? W - src.right : 0),
        src.top < 0 ? -src.top : (src.bottom > H ? H - src.bottom : 0),
      ),
    );
    final dst = Offset.zero & size;
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    // 잘라낸 사진 안에 트러블 위치 표시
    final s = size.width / src.width;
    final inner = Rect.fromLTRB(
      (box.left - src.left) * s,
      (box.top - src.top) * s,
      (box.right - src.left) * s,
      (box.bottom - src.top) * s,
    ).inflate(3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(inner, const Radius.circular(4)),
      Paint()
        ..color = troubleColor(trouble.type)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width > 100 ? 2.5 : 1.5,
    );
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.image != image || old.trouble != trouble;
}

class _LesionTile extends StatelessWidget {
  const _LesionTile({
    required this.image,
    required this.trouble,
    required this.number,
    required this.onTap,
  });
  final ui.Image? image;
  final Trouble trouble;
  final int number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = trouble;
    final c = troubleColor(t.type);
    final meta = [
      if (t.area.isNotEmpty) t.area,
      if (t.size.isNotEmpty) '크기 ${t.size}',
      if (t.inflammation.isNotEmpty) '염증 ${t.inflammation}',
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CropView(image: image, trouble: t, size: 58),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '$number',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          t.type,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      meta,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                  if (t.note.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      t.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, height: 1.35),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.inkSoft),
          ],
        ),
      ),
    );
  }
}

class _LesionSheet extends StatelessWidget {
  const _LesionSheet({
    required this.image,
    required this.trouble,
    required this.number,
  });
  final ui.Image? image;
  final Trouble trouble;
  final int number;

  @override
  Widget build(BuildContext context) {
    final t = trouble;
    final c = troubleColor(t.type);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: _CropView(image: image, trouble: t, size: 220, radius: 20),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '#$number',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t.type,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (t.area.isNotEmpty) _Pill('부위 ${t.area}'),
                if (t.size.isNotEmpty) _Pill('크기 ${t.size}'),
                if (t.inflammation.isNotEmpty) _Pill('염증 ${t.inflammation}'),
                _Pill('탐지 신뢰도 ${(t.confidence * 100).round()}%'),
              ],
            ),
            if (t.note.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                t.note,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_typeInfo[t.type] != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _typeInfo[t.type]!,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            const DisclaimerText(),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.analysis});
  final SkinAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: CustomPaint(
                  painter: _RingPainter(a.score / 100),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${a.score}',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.forest,
                          ),
                        ),
                        const Text(
                          '점',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '피부 컨디션 · ${a.conditionLabel}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Pill('트러블 ${a.troubles.length}개'),
                        _Pill('붉은기 ${a.redness}'),
                        if (a.skinType.isNotEmpty) _Pill(a.skinType),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (a.summary.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              a.summary,
              style: const TextStyle(height: 1.55, fontSize: 14.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.chip,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.line),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(5);
    final base = Paint()
      ..color = AppColors.line.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * v.clamp(0, 1),
      false,
      Paint()
        ..shader = const SweepGradient(
          colors: [AppColors.moss, AppColors.forest],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
}
