import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

/// 원본(4000px+, 5~10MB)을 짧은 변 기준 최대 1024px JPEG 로 줄여 전송 지연을 줄입니다.
/// EXIF 회전도 함께 보정됩니다.
Future<String> prepareImage(String srcPath) async {
  final dir = await getTemporaryDirectory();
  final target =
      '${dir.path}/askskin_${DateTime.now().millisecondsSinceEpoch}.jpg';
  try {
    final out = await FlutterImageCompress.compressAndGetFile(
      srcPath,
      target,
      minWidth: 1024,
      minHeight: 1024,
      quality: 85,
      format: CompressFormat.jpeg,
    );
    if (out != null && await File(out.path).exists()) return out.path;
  } catch (_) {}
  return srcPath; // 압축 실패 시 원본 사용
}
