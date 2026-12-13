import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/daily.dart';
import '../services/pattern_analysis.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/reminder_row.dart';
import 'pattern_screen.dart';
import 'routine_detail_screen.dart';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
String dateLabel(DateTime d) =>
    '${d.month}월 ${d.day}일 (${_weekdays[d.weekday - 1]})';

/// 데일리 케어 탭: [루틴] 체크리스트 / [생활 기록] 기록 + 트러블 패턴 요약
class DailyScreen extends ConsumerStatefulWidget {
  const DailyScreen({super.key});
  @override
  ConsumerState<DailyScreen> createState() => _DailyScreenState();
}

enum _CareTab { routine, lifestyle }

class _DailyScreenState extends ConsumerState<DailyScreen> {
  /// 생활 기록 탭에서 고른 날짜 (루틴 탭은 항상 오늘)
  late DateTime _logDay = dayOf(DateTime.now());
  _CareTab _tab = _CareTab.routine;

  @override
  Widget build(BuildContext context) {
    final today = dayOf(DateTime.now());
    final streak = ref.watch(routineProvider.select((s) => s.streak(today)));

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const AskSkinTopBar(title: '데일리 케어', dark: true),
      body: LeafBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 110),
            children: [
              Row(
                children: [
                  Expanded(
                    child: GlassPill(
                      label: '✅ 루틴',
                      selected: _tab == _CareTab.routine,
                      onTap: () => setState(() => _tab = _CareTab.routine),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GlassPill(
                      label: '📝 생활 기록',
                      selected: _tab == _CareTab.lifestyle,
                      onTap: () => setState(() => _tab = _CareTab.lifestyle),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_tab == _CareTab.routine) ...[
                _TodayHeader(today: today, streak: streak),
                const SizedBox(height: 14),
                _RoutineSection(day: today),
              ] else ...[
                _WeekStrip(
                  today: today,
                  selected: _logDay,
                  onSelect: (d) => setState(() => _logDay = d),
                ),
                const SizedBox(height: 14),
                _LifestyleCard(day: _logDay),
                const SizedBox(height: 16),
                const _PatternSummaryCard(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 루틴 탭 머리: 오늘 날짜 + 연속 일수 + 기록 방식 안내
class _TodayHeader extends StatelessWidget {
  const _TodayHeader({required this.today, required this.streak});
  final DateTime today;
  final int streak;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '오늘 · ${dateLabel(today)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (streak > 0) _Badge('🔥 $streak일 연속'),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '체크하면 오늘 기록으로 바로 저장돼요. 매일 자정에 새로 시작해요.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 12.5,
          ),
        ),
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white24),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// 생활 기록 탭: 최근 7일 중 기록할 날짜 선택. 기록이 있는 날엔 점 표시.
class _WeekStrip extends ConsumerWidget {
  const _WeekStrip({
    required this.today,
    required this.selected,
    required this.onSelect,
  });
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(lifestyleProvider);
    final days = [
      for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i)),
    ];
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
      child: Column(
        children: [
          Row(
            children: [
              for (final d in days)
                Expanded(
                  child: _DayCell(
                    day: d,
                    isToday: d == today,
                    selected: d == selected,
                    recorded: !(logs[dayKey(d)]?.isEmpty ?? true),
                    onTap: () => onSelect(d),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '날짜를 눌러 그날의 기록을 남기거나 고칠 수 있어요 · ● 기록한 날',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.selected,
    required this.recorded,
    required this.onTap,
  });
  final DateTime day;
  final bool isToday, selected, recorded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? const Color(0xFF1E3A2C) : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      label: '${dateLabel(day)}${recorded ? ', 기록 있음' : ''}',
      child: InkWell(
        key: ValueKey('log_day_${dayKey(day)}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text(
                isToday ? '오늘' : _weekdays[day.weekday - 1],
                style: TextStyle(
                  color: fg.withValues(alpha: selected ? 1 : 0.7),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${day.day}',
                style: TextStyle(
                  color: fg,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: recorded ? fg : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- 루틴 체크리스트 ----------------

/// 내가 만든 루틴 목록 (알림 시간 순) + 새 루틴 만들기
class _RoutineSection extends ConsumerWidget {
  const _RoutineSection({required this.day});
  final DateTime day;

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await showRoutineNameDialog(context);
    if (name == null || !context.mounted) return;
    final r = await ref.read(routineProvider.notifier).add(name);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RoutineDetailScreen(routineId: r.id)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routineProvider.select((s) => s.sorted));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 0, 8),
          child: Row(
            children: [
              const Icon(Icons.spa_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              const Expanded(child: CardTitle('내 루틴')),
              TextButton.icon(
                onPressed: () => _create(context, ref),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('새 루틴'),
              ),
            ],
          ),
        ),
        if (routines.isEmpty)
          GlassCard(
            onTap: () => _create(context, ref),
            child: const Column(
              children: [
                Icon(
                  Icons.add_circle_outline_rounded,
                  color: Colors.white,
                  size: 36,
                ),
                SizedBox(height: 10),
                Text(
                  '아직 루틴이 없어요',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '루틴을 만들고 알림 시간과 상세 단계를 정해 보세요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        for (final r in routines) ...[
          _RoutineCard(day: day, routine: r),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _RoutineCard extends ConsumerWidget {
  const _RoutineCard({required this.day, required this.routine});
  final DateTime day;
  final Routine routine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = routine.steps;
    final checked = ref.watch(
      routineProvider.select((s) => s.checked(day, routine.id)),
    );
    final done = steps.where((s) => checked.contains(s.id)).length;
    void open() => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoutineDetailScreen(routineId: routine.id),
      ),
    );

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: ValueKey('routine_open_${routine.id}'),
            onTap: open,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: CardTitle(routine.name)),
                  Text(
                    '상세',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13.5,
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ReminderRow(routineId: routine.id, compact: true),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: steps.isEmpty ? 0 : done / steps.length,
                      minHeight: 6,
                      color: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '$done / ${steps.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (steps.isEmpty)
            InkWell(
              onTap: open,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  '상세 단계가 없어요. 눌러서 추가해 보세요.',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ),
          for (final s in steps)
            _CheckRow(
              label: s.name,
              checked: checked.contains(s.id),
              onTap: () => ref
                  .read(routineProvider.notifier)
                  .toggle(day, routine.id, s.id),
            ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.checked,
    required this.onTap,
  });
  final String label;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: checked ? Colors.white : Colors.transparent,
              border: Border.all(color: Colors.white70, width: 1.6),
            ),
            child: checked
                ? const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: Color(0xFF1E3A2C),
                  )
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: checked ? Colors.white60 : Colors.white,
                fontSize: 15.5,
                decoration: checked ? TextDecoration.lineThrough : null,
                decorationColor: Colors.white60,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------- 생활 기록 ----------------

class _LifestyleCard extends ConsumerWidget {
  const _LifestyleCard({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(lifestyleProvider);
    final notifier = ref.read(lifestyleProvider.notifier);
    final log = notifier.of(day);
    void save(DailyLog l) => notifier.save(l);

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                color: Colors.white,
                size: 24,
              ),
              const SizedBox(width: 8),
              const CardTitle('생활 기록'),
              const Spacer(),
              Text(
                dateLabel(day),
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 저장 상태: 별도 저장 버튼 없이 고르는 즉시 저장됨을 알려 줌
          Row(
            key: const ValueKey('log_status'),
            children: [
              Icon(
                log.isEmpty
                    ? Icons.info_outline_rounded
                    : Icons.check_circle_rounded,
                color: log.isEmpty ? Colors.white60 : Colors.white,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  log.isEmpty
                      ? '아직 기록이 없어요. 항목을 고르면 바로 저장돼요.'
                      : '자동 저장됨 · 바꾸면 바로 반영돼요.',
                  style: TextStyle(
                    color: log.isEmpty ? Colors.white60 : Colors.white,
                    fontSize: 12.5,
                    fontWeight: log.isEmpty ? FontWeight.w400 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '피부 분석 결과와 연결해 트러블 패턴을 찾아드려요.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 18),

          // 수면
          Row(
            children: [
              const _FieldLabel('😴 수면'),
              const Spacer(),
              Text(
                log.sleepHours == null
                    ? '기록 안 함'
                    : '${_fmtHours(log.sleepHours!)}시간',
                style: TextStyle(
                  color: log.sleepHours == null ? Colors.white54 : Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (log.sleepHours != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: '수면 기록 지우기',
                  onPressed: () => save(log.copyWith(clearSleep: true)),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Colors.white54,
                  ),
                ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: log.sleepHours == null
                  ? Colors.white24
                  : Colors.white,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.15),
              thumbColor: log.sleepHours == null
                  ? Colors.white54
                  : Colors.white,
              overlayColor: Colors.white24,
              trackHeight: 4,
            ),
            child: Slider(
              min: 0,
              max: 12,
              divisions: 24,
              value: log.sleepHours ?? 7,
              label: '${_fmtHours(log.sleepHours ?? 7)}시간',
              onChanged: (v) => save(log.copyWith(sleepHours: v)),
            ),
          ),
          const SizedBox(height: 8),

          // 스트레스
          Row(
            children: [
              const _FieldLabel('😣 스트레스'),
              const Spacer(),
              Text(
                log.stress == null ? '기록 안 함' : kStressLabels[log.stress! - 1],
                style: TextStyle(
                  color: log.stress == null ? Colors.white54 : Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 1; i <= 5; i++) ...[
                Expanded(
                  child: GlassPill(
                    label: '$i',
                    selected: log.stress == i,
                    onTap: () => save(
                      log.stress == i
                          ? log.copyWith(clearStress: true)
                          : log.copyWith(stress: i),
                    ),
                  ),
                ),
                if (i < 5) const SizedBox(width: 6),
              ],
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '매우 낮음',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
                Text(
                  '매우 높음',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 생리 주기
          Row(
            children: [
              const _FieldLabel('🩸 생리 중'),
              const Spacer(),
              Switch(
                value: log.period,
                activeTrackColor: Colors.white,
                thumbColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected)
                      ? const Color(0xFF1E3A2C)
                      : Colors.white70,
                ),
                trackOutlineColor: const WidgetStatePropertyAll(Colors.white38),
                inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                onChanged: (v) => save(log.copyWith(period: v)),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 식단
          const _FieldLabel('🍽️ 식단'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in kDietTags)
                GlassPill(
                  label: t.$2,
                  selected: log.diet.contains(t.$1),
                  onTap: () {
                    final d = {...log.diet};
                    if (!d.remove(t.$1)) d.add(t.$1);
                    save(log.copyWith(diet: d));
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _fmtHours(double h) =>
      h == h.roundToDouble() ? h.toInt().toString() : h.toStringAsFixed(1);
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: Colors.white,
      fontSize: 15,
      fontWeight: FontWeight.w600,
    ),
  );
}

// ---------------- 트러블 패턴 요약 ----------------

class _PatternSummaryCard extends ConsumerWidget {
  const _PatternSummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(patternProvider);
    final top = report.insights.where((i) => i.notable).take(2).toList();

    return GlassCard(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const PatternScreen())),
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.insights_rounded, color: Colors.white, size: 22),
              SizedBox(width: 8),
              Expanded(child: CardTitle('트러블 패턴')),
              Icon(Icons.chevron_right_rounded, color: Colors.white, size: 26),
            ],
          ),
          const SizedBox(height: 10),
          if (!report.ready) ...[
            Text(
              '생활 기록이 있는 날의 피부 분석이 '
              '${PatternReport.minLinked}회 이상 쌓이면 패턴을 보여드려요.',
              style: const TextStyle(color: Colors.white70, height: 1.5),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: report.linked / PatternReport.minLinked,
                      minHeight: 6,
                      color: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${report.linked} / ${PatternReport.minLinked}회',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ] else if (top.isEmpty)
            const Text(
              '아직 생활 습관에 따른 뚜렷한 차이는 보이지 않아요. 기록을 계속 쌓아 보세요.',
              style: TextStyle(color: Colors.white70, height: 1.5),
            )
          else
            for (final i in top)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        i.worse
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        i.sentence,
                        style: const TextStyle(
                          color: Colors.white,
                          height: 1.45,
                        ),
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

// ---------------- 공용 소품 ----------------

class CardTitle extends StatelessWidget {
  const CardTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: Colors.white,
      fontSize: 17,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// 유리 배경 위의 선택형 알약 버튼
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? Colors.white : Colors.white.withValues(alpha: 0.10),
    shape: StadiumBorder(
      side: BorderSide(color: selected ? Colors.white : Colors.white30),
    ),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? const Color(0xFF1E3A2C) : Colors.white,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
    ),
  );
}
