import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/daily.dart';
import '../services/reminder_service.dart';
import '../state/providers.dart';

/// 알림 권한 요청 (테스트에서 교체 가능)
final reminderPermissionProvider = Provider<Future<bool> Function()>(
  (_) => ReminderService.instance.requestPermission,
);

/// 루틴 알림 시간 선택 창. 고른 시간을 분(0~1439)으로 돌려줍니다.
Future<int?> pickRoutineTime(
  BuildContext context, {
  required String title,
  required int initialMinutes,
}) async {
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(
      hour: initialMinutes ~/ 60,
      minute: initialMinutes % 60,
    ),
    helpText: '$title 시간',
    cancelText: '취소',
    confirmText: '확인',
  );
  return t == null ? null : t.hour * 60 + t.minute;
}

/// 루틴 알림 켜기/끄기 + 시간 선택 (케어 탭 카드와 루틴 상세 화면에서 공용)
class ReminderRow extends ConsumerWidget {
  const ReminderRow({super.key, required this.routineId, this.compact = false});
  final String routineId;

  /// true면 케어 카드용 작은 크기
  final bool compact;

  void _snack(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  /// 알림 설정을 저장합니다. 켤 때 권한이 없으면 false.
  Future<bool> _apply(BuildContext context, WidgetRef ref, Reminder r) async {
    final routine = ref.read(routineProvider).byId(routineId);
    if (routine == null) return false;
    if (r.enabled) {
      final granted = await ref.read(reminderPermissionProvider)();
      if (!granted) {
        if (context.mounted) {
          _snack(context, '알림 권한이 없어요. 휴대폰 설정에서 AskSkin 알림을 허용해 주세요.');
        }
        return false;
      }
    }
    await ref
        .read(routineProvider.notifier)
        .update(routine.copyWith(reminder: r));
    return true;
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
    bool on,
  ) async {
    final r = routine.reminder;
    final ok = await _apply(context, ref, r.copyWith(enabled: on));
    if (ok && context.mounted) {
      _snack(
        context,
        on
            ? '매일 ${r.label}에 ${routine.name} 알림을 보내드릴게요.'
            : '${routine.name} 알림을 껐어요.',
      );
    }
  }

  /// 시간을 고르면 알림도 함께 켜집니다
  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
  ) async {
    final m = await pickRoutineTime(
      context,
      title: '${routine.name} 알림',
      initialMinutes: routine.reminder.minutes,
    );
    if (m == null || !context.mounted) return;
    final next = routine.reminder.copyWith(enabled: true, minutes: m);
    final ok = await _apply(context, ref, next);
    if (ok && context.mounted) {
      _snack(context, '매일 ${next.label}에 ${routine.name} 알림을 보내드릴게요.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routine = ref.watch(routineProvider.select((s) => s.byId(routineId)));
    if (routine == null) return const SizedBox.shrink();
    final r = routine.reminder;
    final fg = r.enabled ? Colors.white : Colors.white60;

    return Row(
      children: [
        Icon(
          r.enabled
              ? Icons.notifications_active_rounded
              : Icons.notifications_off_outlined,
          color: fg,
          size: compact ? 18 : 22,
        ),
        SizedBox(width: compact ? 6 : 10),
        Expanded(
          child: Text(
            compact ? (r.enabled ? '알림 켜짐' : '알림 꺼짐') : '매일 알림',
            style: TextStyle(
              color: fg,
              fontSize: compact ? 13.5 : 17,
              fontWeight: compact ? FontWeight.w500 : FontWeight.w700,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: '${routine.name} 알림 시간 변경',
          child: InkWell(
            key: ValueKey('reminder_time_$routineId'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => _pickTime(context, ref, routine),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: compact ? 6 : 8,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: r.enabled ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    r.label,
                    style: TextStyle(
                      color: fg,
                      fontSize: compact ? 14 : 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.edit_rounded, color: fg, size: compact ? 14 : 16),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Transform.scale(
          scale: compact ? 0.85 : 1,
          child: Switch(
            key: ValueKey('reminder_switch_$routineId'),
            value: r.enabled,
            activeTrackColor: Colors.white,
            thumbColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? const Color(0xFF1E3A2C)
                  : Colors.white70,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.white38),
            inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
            onChanged: (v) => _toggle(context, ref, routine, v),
          ),
        ),
      ],
    );
  }
}
