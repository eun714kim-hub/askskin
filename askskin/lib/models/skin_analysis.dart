import 'dart:convert';

/// 감지된 트러블 1건. bbox 는 이미지 기준 0~1000 정규화 좌표 [x1, y1, x2, y2].
class Trouble {
  final String type;
  final double confidence;
  final String area;
  final List<double>? bbox;
  final int? id; // 리포트 번호 (1부터)
  final String size; // 작음 / 보통 / 큼
  final String inflammation; // 없음 / 약함 / 강함
  final String note; // 개별 트러블 설명

  const Trouble({
    required this.type,
    required this.confidence,
    required this.area,
    this.bbox,
    this.id,
    this.size = '',
    this.inflammation = '',
    this.note = '',
  });

  factory Trouble.fromJson(Map<String, dynamic> j) => Trouble(
    type: (j['type'] ?? '알 수 없음').toString(),
    confidence: (j['confidence'] as num?)?.toDouble() ?? 0,
    area: (j['area'] ?? '').toString(),
    bbox: (j['bbox'] as List?)?.map((e) => (e as num).toDouble()).toList(),
    id: (j['id'] as num?)?.toInt(),
    size: (j['size'] ?? '').toString(),
    inflammation: (j['inflammation'] ?? '').toString(),
    note: (j['note'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'type': type,
    'confidence': confidence,
    'area': area,
    if (bbox != null) 'bbox': bbox,
    if (id != null) 'id': id,
    if (size.isNotEmpty) 'size': size,
    if (inflammation.isNotEmpty) 'inflammation': inflammation,
    if (note.isNotEmpty) 'note': note,
  };
}

class SkinAnalysis {
  final bool faceDetected;
  final int score; // 0~100 피부 컨디션 점수
  final String redness; // 낮음 / 보통 / 높음
  final String skinType;
  final String summary;
  final List<Trouble> troubles;
  final List<String> careTips;

  const SkinAnalysis({
    required this.faceDetected,
    required this.score,
    required this.redness,
    required this.skinType,
    required this.summary,
    required this.troubles,
    required this.careTips,
  });

  factory SkinAnalysis.fromJson(Map<String, dynamic> j) => SkinAnalysis(
    faceDetected: j['face_detected'] as bool? ?? true,
    score: (j['score'] as num?)?.round() ?? 0,
    redness: (j['redness'] ?? '보통').toString(),
    skinType: (j['skin_type'] ?? '').toString(),
    summary: (j['summary'] ?? '').toString(),
    troubles: ((j['troubles'] as List?) ?? [])
        .map((e) => Trouble.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    careTips: ((j['care_tips'] as List?) ?? [])
        .map((e) => e.toString())
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'face_detected': faceDetected,
    'score': score,
    'redness': redness,
    'skin_type': skinType,
    'summary': summary,
    'troubles': troubles.map((t) => t.toJson()).toList(),
    'care_tips': careTips,
  };

  /// 트러블 유형별 개수
  Map<String, int> get countsByType {
    final m = <String, int>{};
    for (final t in troubles) {
      m[t.type] = (m[t.type] ?? 0) + 1;
    }
    return m;
  }

  String get conditionLabel {
    if (score >= 80) return '좋음';
    if (score >= 60) return '보통';
    if (score >= 40) return '관리 필요';
    return '집중 관리';
  }
}

/// 저장된 진단 기록
class HistoryEntry {
  final String id;
  final DateTime date;
  final String imagePath;
  final SkinAnalysis analysis;

  const HistoryEntry({
    required this.id,
    required this.date,
    required this.imagePath,
    required this.analysis,
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    imagePath: j['image_path'] as String,
    analysis: SkinAnalysis.fromJson(
      Map<String, dynamic>.from(j['analysis'] as Map),
    ),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'image_path': imagePath,
    'analysis': analysis.toJson(),
  };

  String encode() => jsonEncode(toJson());
}

enum ChatRole { user, bot }

class ChatMessage {
  final ChatRole role;
  final String text;
  final List<String> tips;

  const ChatMessage({
    required this.role,
    required this.text,
    this.tips = const [],
  });

  Map<String, dynamic> toJson() => {
    'role': role == ChatRole.user ? 'user' : 'model',
    'text': text,
  };
}

class ChatReply {
  final String reply;
  final List<String> tips;
  final List<String> quickReplies;

  const ChatReply({
    required this.reply,
    this.tips = const [],
    this.quickReplies = const [],
  });

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
    reply: (j['reply'] ?? '').toString(),
    tips: ((j['tips'] as List?) ?? []).map((e) => e.toString()).toList(),
    quickReplies: ((j['quick_replies'] as List?) ?? [])
        .map((e) => e.toString())
        .toList(),
  );
}
