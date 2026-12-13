import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/skin_analysis.dart';

/// 진단 이력 로컬 저장소 (이미지는 앱 문서 폴더, 메타데이터는 SharedPreferences).
/// 추후 Firebase Firestore/Storage 로 교체할 수 있도록 인터페이스를 단순하게 유지합니다.
class HistoryStore {
  static const _key = 'history_v1';

  Future<List<HistoryEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? [];
    final entries = <HistoryEntry>[];
    for (final s in list) {
      try {
        entries.add(
          HistoryEntry.fromJson(jsonDecode(s) as Map<String, dynamic>),
        );
      } catch (_) {}
    }
    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries;
  }

  Future<HistoryEntry> add(String imagePath, SkinAnalysis analysis) async {
    final dir = await getApplicationDocumentsDirectory();
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final saved = await File(imagePath).copy('${dir.path}/skin_$id.jpg');
    final entry = HistoryEntry(
      id: id,
      date: DateTime.now(),
      imagePath: saved.path,
      analysis: analysis,
    );
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? [];
    list.add(entry.encode());
    await prefs.setStringList(_key, list);
    return entry;
  }

  /// 이미 만들어진 기록을 그대로 추가 (시연 데이터 등, 사진 파일 복사 없음)
  Future<void> addEntries(List<HistoryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? [];
    list.addAll(entries.map((e) => e.encode()));
    await prefs.setStringList(_key, list);
  }

  Future<void> remove(HistoryEntry entry) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? [];
    list.removeWhere((s) => s.contains('"id":"${entry.id}"'));
    await prefs.setStringList(_key, list);
    await _deleteFile(entry.imagePath);
  }

  /// 여러 기록을 한 번에 삭제
  Future<void> removeMany(Iterable<HistoryEntry> entries) async {
    final ids = entries.map((e) => '"id":"${e.id}"').toList();
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? [];
    list.removeWhere((s) => ids.any(s.contains));
    await prefs.setStringList(_key, list);
    for (final e in entries) {
      await _deleteFile(e.imagePath);
    }
  }

  /// 모든 기록과 저장된 사진 삭제
  Future<void> clear() async {
    final all = await load();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    for (final e in all) {
      await _deleteFile(e.imagePath);
    }
  }

  Future<void> _deleteFile(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }
}
