import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/daily.dart';
import '../models/skin_analysis.dart';
import '../state/providers.dart';

/// 발표·시연용 샘플 데이터.
///
/// 최근 20일치 생활 기록과 이틀 간격 피부 분석 10회를 만들어
/// 트러블 패턴 화면이 바로 채워지도록 합니다.
/// - 이미 직접 기록한 날의 생활 기록은 건드리지 않습니다.
/// - 오늘은 비워 두어 시연 중에 직접 기록·촬영할 수 있게 합니다.
/// - 넣은 항목은 따로 기억해 두었다가 [DemoSeedNotifier.remove] 로 그것만 지웁니다.
class DemoSeedNotifier extends Notifier<bool> {
  static const _key = 'demo_seed_v1';
  static const days = 20;

  @override
  bool build() => ref.read(sharedPrefsProvider).getString(_key) != null;

  Future<void> insert({DateTime? now}) async {
    if (state) return;
    final today = dayOf(now ?? DateTime.now());
    final existing = ref.read(lifestyleProvider);

    // 1) 생활 기록: 4일씩 "무리한 기간"과 "잘 지킨 기간"이 번갈아 옴
    final seeded = <DailyLog>[];
    for (var d = 1; d <= days; d++) {
      final key = dayKey(today.subtract(Duration(days: d)));
      final current = existing[key];
      if (current != null && !current.isEmpty) continue; // 직접 쓴 기록 보존
      seeded.add(_log(key, d));
    }
    final merged = {...existing, for (final l in seeded) l.day: l};

    // 2) 피부 분석: 1, 3, 5 … 19일 전 저녁. 트러블 수는 그 전 3일 생활에 따라 결정
    final rnd = Random(714);
    final entries = <HistoryEntry>[];
    for (var d = 1; d < days; d += 2) {
      final day = today.subtract(Duration(days: d));
      final window = [
        for (var i = 0; i < 3; i++)
          merged[dayKey(day.subtract(Duration(days: i)))],
      ].whereType<DailyLog>().toList();
      entries.add(
        HistoryEntry(
          id: 'demo_${dayKey(day)}',
          date: day.add(const Duration(hours: 21, minutes: 10)),
          imagePath: '', // 사진 없음 (화면에는 빈 배경으로 표시)
          analysis: _analysis(window, rnd),
        ),
      );
    }

    await ref.read(lifestyleProvider.notifier).saveAll(seeded);
    await ref.read(historyProvider.notifier).addAll(entries);
    await ref
        .read(sharedPrefsProvider)
        .setString(
          _key,
          jsonEncode({
            'days': seeded.map((l) => l.day).toList(),
            'history': entries.map((e) => e.id).toList(),
          }),
        );
    state = true;
  }

  Future<void> remove() async {
    final prefs = ref.read(sharedPrefsProvider);
    final raw = prefs.getString(_key);
    if (raw == null) return;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final logDays = (j['days'] as List).cast<String>();
    final ids = (j['history'] as List).cast<String>().toSet();

    await ref.read(lifestyleProvider.notifier).removeDays(logDays);
    final history = await ref.read(historyProvider.future);
    await ref
        .read(historyProvider.notifier)
        .removeMany(history.where((e) => ids.contains(e.id)));
    await prefs.remove(_key);
    state = false;
  }

  /// d 일 전의 생활 기록
  static DailyLog _log(String key, int d) {
    final busy = (d ~/ 4).isOdd; // 4~7, 12~15일 전 … 이 무리한 기간
    final period = d >= 9 && d <= 13;
    if (busy) {
      return DailyLog(
        day: key,
        sleepHours: d.isEven ? 4.5 : 5,
        stress: d % 3 == 0 ? 5 : 4,
        period: period,
        diet: {
          'greasy',
          'late',
          if (d.isOdd) 'sweet',
          if (d % 4 == 1) 'alcohol',
        },
      );
    }
    return DailyLog(
      day: key,
      sleepHours: d.isEven ? 7.5 : 7,
      stress: d % 3 == 0 ? 2 : 1,
      period: period,
      diet: {'water', 'veggie', if (d % 5 == 0) 'dairy'},
    );
  }

  static const _pool = [
    ('면포성(좁쌀) 여드름', '이마', '작음', '없음'),
    ('면포성(좁쌀) 여드름', '코', '작음', '없음'),
    ('구진성 여드름', '볼', '보통', '약함'),
    ('구진성 여드름', '턱', '보통', '약함'),
    ('농포성 여드름', '볼', '보통', '강함'),
    ('농포성 여드름', '턱', '보통', '강함'),
  ];

  /// 분석 전 3일 생활에 따라 트러블 수·점수가 달라지는 분석 결과
  static SkinAnalysis _analysis(List<DailyLog> window, Random rnd) {
    final sleeps = window.map((l) => l.sleepHours).whereType<double>();
    final avgSleep = sleeps.isEmpty
        ? 7.0
        : sleeps.reduce((a, b) => a + b) / sleeps.length;
    final maxStress = window
        .map((l) => l.stress ?? 0)
        .fold<int>(0, (a, b) => max(a, b));
    final greasy = window.any((l) => l.diet.contains('greasy'));
    final period = window.any((l) => l.period);

    var n = 1 + rnd.nextInt(2);
    if (avgSleep < 6) n += 2;
    if (maxStress >= 4) n += 1;
    if (greasy) n += 1;
    if (period) n += 2;

    final troubles = [
      for (var i = 0; i < n; i++)
        () {
          // 컨디션이 나쁠수록 염증성(구진·농포) 비중이 커짐
          final p = _pool[i < 2 ? i : 2 + rnd.nextInt(n >= 5 ? 4 : 2)];
          return Trouble(
            type: p.$1,
            confidence: 0.7 + rnd.nextDouble() * 0.25,
            area: p.$2,
            id: i + 1,
            size: p.$3,
            inflammation: p.$4,
            note: '${p.$2} 부위의 ${p.$1}이에요.',
          );
        }(),
    ];
    final score = (92 - n * 4 - rnd.nextInt(4)).clamp(40, 95);
    final redness = n >= 6 ? '높음' : (n >= 4 ? '보통' : '낮음');
    return SkinAnalysis(
      faceDetected: true,
      score: score,
      redness: redness,
      skinType: '복합성',
      summary: n >= 5
          ? '볼과 턱에 염증성 트러블 $n개가 관찰돼요. 자극을 줄이고 진정·보습에 집중해 주세요.'
          : '트러블 $n개가 관찰되지만 전반적으로 안정적인 상태예요. 지금 루틴을 유지해 주세요.',
      troubles: troubles,
      careTips: n >= 5
          ? const ['저자극 세안제로 부드럽게 세안', '시카·판테놀로 진정 보습', '트러블은 손대지 말고 패치 사용']
          : const ['지금 루틴 유지하기', '자외선 차단제 꼼꼼히 바르기', '충분한 수면 지키기'],
    );
  }
}

final demoSeedProvider = NotifierProvider<DemoSeedNotifier, bool>(
  DemoSeedNotifier.new,
);
