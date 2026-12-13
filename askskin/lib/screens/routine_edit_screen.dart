import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/daily.dart';
import '../services/reminder_service.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'daily_screen.dart' show CardTitle, GlassPill;

/// 루틴 단계 편집 + 알림 시간 설정
class RoutineEditScreen extends ConsumerStatefulWidget {
  const RoutineEditScreen({super.key, required this.initialSlot});
  final RoutineSlot initialSlot;
  @override
  ConsumerState<RoutineEditScreen> createState() => _RoutineEditScreenState();
}

class _RoutineEditScreenState extends ConsumerState<RoutineEditScreen> {
  late RoutineSlot _slot = widget.initialSlot;
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  RoutineNotifier get _n => ref.read(routineProvider.notifier);

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  void _add(List<RoutineStep> steps) {
    final name = _input.text.trim();
    if (name.isEmpty) return;
    _n.setSteps(_slot, [
      ...steps,
      RoutineStep(
        id: '${_slot.code}_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
      ),
    ]);
    _input.clear();
  }

  Future<void> _toggleReminder(Reminder r, bool on) async {
    if (on) {
      final granted = await ReminderService.instance.requestPermission();
      if (!granted) {
        if (mounted) _snack('알림 권한이 없어요. 휴대폰 설정에서 AskSkin 알림을 허용해 주세요.');
        return;
      }
    }
    await _n.setReminder(_slot, r.copyWith(enabled: on));
    if (on && mounted) _snack('매일 ${r.label}에 ${_slot.title} 알림을 보내드릴게요.');
  }

  Future<void> _pickTime(Reminder r) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: r.hour, minute: r.minute),
      helpText: '${_slot.title} 알림 시간',
    );
    if (t == null) return;
    await _n.setReminder(_slot, r.copyWith(minutes: t.hour * 60 + t.minute));
  }

  @override
  Widget build(BuildContext context) {
    final routine = ref.watch(routineProvider);
    final steps = routine.steps[_slot]!;
    final reminder = routine.reminders[_slot]!;

    return Scaffold(
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: true,
      appBar: const AskSkinTopBar(title: '루틴 편집', dark: true, showHome: false),
      body: LeafBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 64, 20, 12),
                child: Row(
                  children: [
                    for (final s in RoutineSlot.values) ...[
                      Expanded(
                        child: GlassPill(
                          label:
                              '${s == RoutineSlot.morning ? '☀️' : '🌙'} ${s.title}',
                          selected: s == _slot,
                          onTap: () => setState(() => _slot = s),
                        ),
                      ),
                      if (s == RoutineSlot.morning) const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GlassCard(
                  padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.notifications_rounded,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(child: CardTitle('매일 알림')),
                      TextButton(
                        onPressed: () => _pickTime(reminder),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: Text(
                          reminder.label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Switch(
                        value: reminder.enabled,
                        activeTrackColor: Colors.white,
                        thumbColor: WidgetStateProperty.resolveWith(
                          (s) => s.contains(WidgetState.selected)
                              ? const Color(0xFF1E3A2C)
                              : Colors.white70,
                        ),
                        trackOutlineColor: const WidgetStatePropertyAll(
                          Colors.white38,
                        ),
                        inactiveTrackColor: Colors.white.withValues(
                          alpha: 0.1,
                        ),
                        onChanged: (v) => _toggleReminder(reminder, v),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 6),
                child: Row(
                  children: [
                    Text(
                      '단계 ${steps.length}개 · 길게 눌러 순서 변경',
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
                    _n.setSteps(_slot, l);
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
                            onPressed: () => _n.setSteps(
                              _slot,
                              [...steps]..removeAt(i),
                            ),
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
                        onSubmitted: (_) => _add(steps),
                        decoration: InputDecoration(
                          hintText: '새 단계 (예: 레티놀 세럼)',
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
                      onPressed: () => _add(steps),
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
