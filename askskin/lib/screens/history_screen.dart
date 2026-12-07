import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/skin_analysis.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'report_screen.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  bool _editing = false;
  final _selected = <String>{};

  void _toggleEdit() => setState(() {
    _editing = !_editing;
    _selected.clear();
  });

  void _toggle(HistoryEntry e) => setState(() {
    if (!_selected.remove(e.id)) _selected.add(e.id);
  });

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _deleteSelected(List<HistoryEntry> list) async {
    final targets = list.where((e) => _selected.contains(e.id)).toList();
    if (targets.isEmpty) return;
    final ok = await confirmDelete(
      context,
      title: '선택한 기록 삭제',
      message: '${targets.length}개의 진단 기록과 사진을 삭제할까요?\n삭제한 기록은 되돌릴 수 없어요.',
    );
    if (!ok) return;
    await ref.read(historyProvider.notifier).removeMany(targets);
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _editing = false;
    });
    _snack('${targets.length}개의 기록을 삭제했어요.');
  }

  Future<void> _deleteAll(int count) async {
    final ok = await confirmDelete(
      context,
      title: '전체 기록 삭제',
      message: '저장된 진단 기록 $count개와 사진을 모두 삭제할까요?\n삭제한 기록은 되돌릴 수 없어요.',
    );
    if (!ok) return;
    await ref.read(historyProvider.notifier).clear();
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _editing = false;
    });
    _snack('모든 기록을 삭제했어요.');
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(historyProvider);
    final list = history.value ?? const <HistoryEntry>[];
    final allSelected = list.isNotEmpty && _selected.length == list.length;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AskSkinTopBar(
        title: _editing ? '${_selected.length}개 선택' : '피부 히스토리',
        dark: true,
        actions: [
          if (list.isNotEmpty)
            TextButton(
              onPressed: _toggleEdit,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(
                _editing ? '완료' : '편집',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: LeafBackground(
        child: SafeArea(
          child: history.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('기록을 불러오지 못했어요: $e')),
            data: (list) {
              if (list.isEmpty) {
                return const Center(
                  child: Text(
                    '아직 분석 기록이 없어요.\n첫 피부 촬영을 시작해 보세요!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, height: 1.6),
                  ),
                );
              }
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 64, 20, 24),
                      children: [
                        if (!_editing) ...[
                          _TrendCard(entries: list),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 8),
                            child: Text(
                              '기록을 왼쪽으로 밀거나 길게 눌러 삭제할 수 있어요.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ] else
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => setState(() {
                                if (allSelected) {
                                  _selected.clear();
                                } else {
                                  _selected
                                    ..clear()
                                    ..addAll(list.map((e) => e.id));
                                }
                              }),
                              icon: Icon(
                                allSelected
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                              ),
                              label: Text(allSelected ? '선택 해제' : '전체 선택'),
                            ),
                          ),
                        for (var i = 0; i < list.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _editing
                                ? _HistoryTile(
                                    entry: list[i],
                                    prev: i + 1 < list.length
                                        ? list[i + 1]
                                        : null,
                                    selecting: true,
                                    selected: _selected.contains(list[i].id),
                                    onTap: () => _toggle(list[i]),
                                  )
                                : Dismissible(
                                    key: ValueKey(list[i].id),
                                    direction: DismissDirection.endToStart,
                                    background: Container(
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.only(right: 24),
                                      decoration: BoxDecoration(
                                        color: AppColors.warn.withValues(
                                          alpha: 0.85,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Icon(
                                            Icons.delete_outline,
                                            color: Colors.white,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            '삭제',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    confirmDismiss: (_) => confirmDelete(
                                      context,
                                      title: '기록 삭제',
                                      message: '이 진단 기록과 사진을 삭제할까요?',
                                    ),
                                    onDismissed: (_) {
                                      ref
                                          .read(historyProvider.notifier)
                                          .remove(list[i]);
                                      _snack('기록을 삭제했어요.');
                                    },
                                    child: _HistoryTile(
                                      entry: list[i],
                                      prev: i + 1 < list.length
                                          ? list[i + 1]
                                          : null,
                                      onLongPress: () => setState(() {
                                        _editing = true;
                                        _selected
                                          ..clear()
                                          ..add(list[i].id);
                                      }),
                                    ),
                                  ),
                          ),
                      ],
                    ),
                  ),
                  if (_editing)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _deleteAll(list.length),
                              child: const Text(
                                '전체 삭제',
                                style: TextStyle(color: AppColors.warn),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.warn,
                              ),
                              onPressed: _selected.isEmpty
                                  ? null
                                  : () => _deleteSelected(list),
                              child: Text('선택 삭제 (${_selected.length})'),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.entry,
    this.prev,
    this.selecting = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
  });
  final HistoryEntry entry;
  final HistoryEntry? prev;
  final bool selecting;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final a = entry.analysis;
    final d = entry.date;
    final diff = prev == null ? null : a.score - prev!.analysis.score;
    return GestureDetector(
      onTap:
          onTap ??
          () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => ReportScreen(entry: entry))),
      onLongPress: onLongPress,
      child: SoftCard(
        padding: const EdgeInsets.all(12),
        color: selected ? const Color(0xFFF3E3DC) : null,
        child: Row(
          children: [
            if (selecting) ...[
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? AppColors.warn : AppColors.inkSoft,
                size: 26,
              ),
              const SizedBox(width: 10),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(entry.imagePath),
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Container(width: 60, height: 60, color: AppColors.sand),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')} '
                    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '트러블 ${a.troubles.length}개 · 붉은기 ${a.redness}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${a.score}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.forest,
                  ),
                ),
                if (diff != null && diff != 0)
                  Text(
                    '${diff > 0 ? '▲' : '▼'} ${diff.abs()}',
                    style: TextStyle(
                      fontSize: 12,
                      color: diff > 0 ? AppColors.leaf : AppColors.warn,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 최근 기록 점수 추이 (최대 10회)
class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.entries});
  final List<HistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final pts = entries
        .take(10)
        .toList()
        .reversed
        .map((e) => e.analysis.score.toDouble())
        .toList();
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '피부 컨디션 변화',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '최근 ${pts.length}회 분석 점수',
            style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 110,
            width: double.infinity,
            child: CustomPaint(painter: _TrendPainter(pts)),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.pts);
  final List<double> pts;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppColors.line.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (final v in [0.0, 0.5, 1.0]) {
      final y = 8 + (size.height - 16) * v;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (pts.isEmpty) return;
    Offset at(int i) {
      final x = pts.length == 1
          ? size.width / 2
          : 10 + (size.width - 20) * i / (pts.length - 1);
      final y = 8 + (size.height - 16) * (1 - pts[i] / 100);
      return Offset(x, y);
    }

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.forest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < pts.length; i++) {
      canvas.drawCircle(at(i), 4.5, Paint()..color = AppColors.card);
      canvas.drawCircle(
        at(i),
        4.5,
        Paint()
          ..color = AppColors.forest
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.pts != pts;
}
