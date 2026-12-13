import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/daily.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/reminder_row.dart';

/// 루틴 이름 입력 창 (새 루틴 만들기 · 이름 바꾸기). 취소하면 null.
Future<String?> showRoutineNameDialog(
  BuildContext context, {
  String initial = '',
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(initial: initial),
  );
  final t = name?.trim() ?? '';
  return t.isEmpty ? null : t;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});
  final String initial;
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.initial.isEmpty;
    return AlertDialog(
      title: Text(isNew ? '새 루틴' : '루틴 이름 바꾸기'),
      content: TextField(
        controller: _c,
        autofocus: true,
        maxLength: 20,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(hintText: '예: 아침 루틴, 운동 후 케어'),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_c.text),
          child: Text(isNew ? '만들기' : '저장'),
        ),
      ],
    );
  }
}

/// 루틴 상세: 이름 · 알림 시간 · 상세 단계 추가/삭제/순서 변경 · 루틴 삭제
class RoutineDetailScreen extends ConsumerStatefulWidget {
  const RoutineDetailScreen({super.key, required this.routineId});
  final String routineId;
  @override
  ConsumerState<RoutineDetailScreen> createState() =>
      _RoutineDetailScreenState();
}

class _RoutineDetailScreenState extends ConsumerState<RoutineDetailScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  RoutineNotifier get _n => ref.read(routineProvider.notifier);

  void _setSteps(Routine r, List<RoutineStep> steps) =>
      _n.update(r.copyWith(steps: steps));

  void _add(Routine r) {
    final name = _input.text.trim();
    if (name.isEmpty) return;
    _setSteps(r, [
      ...r.steps,
      RoutineStep(id: 's${DateTime.now().microsecondsSinceEpoch}', name: name),
    ]);
    _input.clear();
  }

  Future<void> _rename(Routine r) async {
    final name = await showRoutineNameDialog(context, initial: r.name);
    if (name != null) await _n.update(r.copyWith(name: name));
  }

  Future<void> _delete(Routine r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${r.name}을(를) 삭제할까요?'),
        content: const Text('상세 단계와 체크 기록, 알림이 함께 삭제돼요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.of(context).pop();
    await _n.remove(r.id);
  }

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(
      routineProvider.select((s) => s.byId(widget.routineId)),
    );
    if (r == null) {
      return const Scaffold(body: LeafBackground(child: SizedBox()));
    }
    final steps = r.steps;

    return Scaffold(
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: true,
      appBar: AskSkinTopBar(
        title: r.name,
        dark: true,
        showHome: false,
        actions: [
          IconButton(
            tooltip: '이름 바꾸기',
            onPressed: () => _rename(r),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: '루틴 삭제',
            onPressed: () => _delete(r),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: LeafBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 64, 20, 0),
                child: GlassCard(
                  padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                  child: ReminderRow(routineId: r.id),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 6),
                child: Row(
                  children: [
                    Text(
                      steps.isEmpty
                          ? '아래에서 상세 단계를 추가해 보세요'
                          : '단계 ${steps.length}개 · 길게 눌러 순서 변경',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: steps.length,
                  onReorderItem: (from, to) {
                    final l = [...steps];
                    l.insert(to, l.removeAt(from));
                    _setSteps(r, l);
                  },
                  proxyDecorator: (child, _, _) =>
                      Material(color: Colors.transparent, child: child),
                  itemBuilder: (_, i) => Padding(
                    key: ValueKey(steps[i].id),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(
                      radius: 18,
                      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                      child: Row(
                        children: [
                          Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              steps[i].name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '삭제',
                            onPressed: () =>
                                _setSteps(r, [...steps]..removeAt(i)),
                            icon: const Icon(
                              Icons.remove_circle_outline_rounded,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        style: const TextStyle(color: Colors.white),
                        cursorColor: Colors.white,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _add(r),
                        decoration: InputDecoration(
                          hintText: '상세 단계 (예: 레티놀 세럼)',
                          hintStyle: const TextStyle(color: Colors.white54),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.10),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(color: Colors.white30),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(color: Colors.white30),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      onPressed: () => _add(r),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1E3A2C),
                        minimumSize: const Size(52, 52),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      tooltip: '단계 추가',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
