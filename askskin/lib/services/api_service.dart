import 'dart:math';

import 'package:dio/dio.dart';

import '../models/skin_analysis.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// FastAPI 백엔드(/api/v1/analyze, /api/v1/chat) 클라이언트.
/// Gemini API 키는 앱이 아닌 서버 환경변수에만 둡니다.
class ApiService {
  ApiService(String baseUrl)
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 120),
        ),
      );

  final Dio _dio;

  /// 클라우드 무료 서버(Render 등)는 쉬다가 깨어나는 데 30초~1분이 걸립니다.
  /// 앱을 켜자마자 미리 깨워 두면 첫 분석이 덜 기다려집니다. 실패는 무시합니다.
  Future<void> wakeUp() async {
    try {
      await _dio.get('/health');
    } catch (_) {}
  }

  Future<SkinAnalysis> analyze(String imagePath) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(imagePath, filename: 'skin.jpg'),
      });
      final res = await _dio.post('/api/v1/analyze', data: form);
      return SkinAnalysis.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw ApiException(_describe(e));
    }
  }

  Future<ChatReply> chat({
    required SkinAnalysis? analysis,
    required List<ChatMessage> history,
    String? message,
    Map<String, dynamic>? lifestyle,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/chat',
        data: {
          'analysis': analysis?.toJson(),
          'history': history.map((m) => m.toJson()).toList(),
          'message': message,
          // 최근 생활 기록·루틴·트러블 패턴 요약 (없으면 생략)
          'lifestyle': ?lifestyle,
        },
      );
      return ChatReply.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw ApiException(_describe(e));
    }
  }

  String _describe(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.connectionError:
        return '서버에 연결할 수 없어요. 네트워크 또는 서버 주소를 확인해 주세요.';
      case DioExceptionType.receiveTimeout:
        return '응답이 지연되고 있어요. 잠시 후 다시 시도해 주세요.';
      default:
        final detail = e.response?.data is Map
            ? (e.response!.data as Map)['detail']
            : null;
        return detail?.toString() ?? '요청 처리 중 오류가 발생했어요.';
    }
  }
}

/// 서버 없이 화면 흐름을 확인하기 위한 데모 응답.
class DemoAi {
  static final _rnd = Random();

  static Future<SkinAnalysis> analyze() async {
    await Future.delayed(const Duration(milliseconds: 1800));
    final pool = [
      ('농포성 여드름', '볼'),
      ('구진성 여드름', '볼'),
      ('면포성(좁쌀) 여드름', '이마'),
      ('면포성(좁쌀) 여드름', '이마'),
      ('화농성(결절성) 여드름', '턱'),
      ('구진성 여드름', '턱'),
    ];
    final n = 3 + _rnd.nextInt(3);
    final troubles = List.generate(n, (i) {
      final p = pool[_rnd.nextInt(pool.length)];
      final (cx, cy) = switch (p.$2) {
        '이마' => (380 + _rnd.nextInt(240), 230 + _rnd.nextInt(80)),
        '턱' => (420 + _rnd.nextInt(160), 720 + _rnd.nextInt(60)),
        _ => (
          _rnd.nextBool() ? 300 + _rnd.nextInt(80) : 620 + _rnd.nextInt(80),
          520 + _rnd.nextInt(120),
        ),
      };
      return Trouble(
        type: p.$1,
        confidence: 0.72 + _rnd.nextDouble() * 0.25,
        area: p.$2,
        bbox: [cx - 22.0, cy - 22.0, cx + 22.0, cy + 22.0],
      );
    });
    return SkinAnalysis(
      faceDetected: true,
      score: 58 + _rnd.nextInt(25),
      redness: ['보통', '높음'][_rnd.nextInt(2)],
      skinType: '복합성',
      summary: '트러블 $n개와 함께 볼 주변 붉은기가 관찰돼요. 자극을 줄이고 수분 공급과 진정에 집중하는 것이 좋아요.',
      troubles: troubles,
      careTips: const ['저자극 수분 크림 사용', '과도한 세안 피하기', '자외선 차단제 꼭 바르기'],
    );
  }

  /// 데모용: 생활 기록 요약에서 눈에 띄는 점을 한두 문장으로
  static List<String> _lifestyleNotes(Map<String, dynamic>? ls) {
    if (ls == null) return const [];
    final notes = <String>[];
    final patterns = (ls['trouble_patterns'] as List?)?.cast<String>() ?? [];
    if (patterns.isNotEmpty) {
      notes.add('기록을 보니 ${patterns.first.split(' (분석').first}');
    }
    final sleep = ls['avg_sleep_hours'] as double?;
    if (sleep != null && sleep < 6.5) {
      notes.add('최근 평균 수면이 $sleep시간으로 짧은 편이에요. 수면이 부족하면 피지 분비와 염증이 늘 수 있어요.');
    }
    final days = (ls['recent_days'] as List?)?.cast<Map>() ?? [];
    if (days.any((d) => '${d['stress']}'.contains('높음'))) {
      notes.add('스트레스가 높은 날이 있었네요. 스트레스는 트러블을 악화시킬 수 있어요.');
    }
    if (days.any((d) => d['period'] == true)) {
      notes.add('생리 기간 전후에는 호르몬 변화로 턱 주변 트러블이 생기기 쉬워요.');
    }
    final diet = days.expand((d) => (d['diet'] as List?) ?? []).toSet();
    final risky = ['유제품', '단 음식', '기름진 음식', '음주', '야식'].where(diet.contains);
    if (risky.isNotEmpty) {
      notes.add('최근 ${risky.join('·')} 기록이 있어요. 트러블이 올라올 때는 잠시 줄여 보는 것도 방법이에요.');
    }
    return notes;
  }

  static Future<ChatReply> chat(
    SkinAnalysis? a,
    String? message, {
    Map<String, dynamic>? lifestyle,
  }) async {
    await Future.delayed(const Duration(milliseconds: 1200));
    final notes = _lifestyleNotes(lifestyle);
    if (message == null) {
      final n = a?.troubles.length ?? 0;
      return ChatReply(
        reply:
            '사진 분석 결과, 고객님의 피부는 트러블 $n개와 함께 붉은기가 ${a?.redness ?? '보통'} 수준으로 확인되었어요.\n\n'
            '${notes.isEmpty ? '' : '${notes.take(2).join(' ')}\n\n'}'
            '자극을 줄이고, 수분을 충분히 공급하는 순한 스킨케어를 추천드려요. 특히 논코메도제닉 제품을 사용해 보세요. 🌿',
        tips: a?.careTips.isNotEmpty == true
            ? a!.careTips
            : const ['저자극 수분 크림 사용', '과도한 세안 피하기', '자외선 차단제 꼭 바르기'],
        quickReplies: [
          '진정 성분 추천해줘',
          if (lifestyle != null) '내 생활 습관 어때?' else '패치 붙여도 될까?',
          '피부과 내원 기준 알려줘',
        ],
      );
    }
    if (message.contains('생활') || message.contains('습관') || message.contains('수면')) {
      if (lifestyle == null) {
        return const ChatReply(
          reply: '아직 생활 기록이 없어요. 케어 탭에서 수면·스트레스·식단을 기록해 주시면 피부와 연결해서 봐 드릴게요. 📝',
          tips: ['하루 7시간 이상 수면', '물 자주 마시기', '자기 전 휴대폰 줄이기'],
          quickReplies: ['진정 성분 추천해줘', '피부과 내원 기준 알려줘'],
        );
      }
      return ChatReply(
        reply: notes.isEmpty
            ? '최근 생활 기록을 보면 크게 걱정되는 습관은 보이지 않아요. 지금처럼 꾸준히 기록하고 루틴을 지켜 주세요. 👍'
            : notes.join('\n'),
        tips: const ['7시간 이상 자기', '당·유제품 잠시 줄이기', '자기 전 10분 스트레칭'],
        quickReplies: const ['진정 성분 추천해줘', '피부과 내원 기준 알려줘'],
      );
    }
    if (message.contains('성분')) {
      return const ChatReply(
        reply:
            '붉은기와 트러블 진정에는 이런 성분이 도움이 될 수 있어요. 처음 쓰는 제품은 귀 뒤나 턱선에 먼저 테스트해 보세요.',
        tips: ['병풀(시카) · 마데카소사이드', '판테놀 · 알란토인', '나이아신아마이드 (저농도부터)'],
        quickReplies: ['각질 제거는 해도 돼?', '패치 붙여도 될까?'],
      );
    }
    if (message.contains('패치')) {
      return const ChatReply(
        reply: '고름이 차오른 화농성 트러블에는 하이드로콜로이드 패치가 외부 자극과 손 접촉을 막아 도움이 될 수 있어요. 손으로 짜는 것은 흉터·색소침착 위험이 있어 피하는 게 좋아요.',
        tips: ['세안 후 완전히 건조된 상태에서 부착', '하얗게 부풀면 교체', '상처가 열려 있으면 사용 전 소독'],
        quickReplies: ['진정 성분 추천해줘', '피부과 내원 기준 알려줘'],
      );
    }
    if (message.contains('피부과') || message.contains('병원')) {
      return const ChatReply(
        reply: '다음과 같은 경우에는 홈케어보다 피부과 전문의 상담을 권해드려요.',
        tips: [
          '통증이 심하거나 붓고 열감이 있을 때',
          '2~3주 이상 호전 없이 반복될 때',
          '흉터·색소침착이 남기 시작할 때',
        ],
        quickReplies: ['진정 성분 추천해줘', '생활 습관 팁 알려줘'],
      );
    }
    return const ChatReply(
      reply:
          '데모 모드에서는 간단한 답변만 제공돼요. 설정에서 서버 주소를 연결하면 Gemini 기반 맞춤 상담을 받을 수 있어요.',
      quickReplies: ['진정 성분 추천해줘', '패치 붙여도 될까?', '피부과 내원 기준 알려줘'],
    );
  }
}
