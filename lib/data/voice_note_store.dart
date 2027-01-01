import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// 语音便签与日记的轻量关联（V1.0.1）：
/// 不改动日记数据库结构，只在本机偏好里记录 diaryId → 音频文件路径/时长；
/// 音频文件本身存在应用私有目录 voice_notes/，默认不进入 JSON 备份。
class VoiceNoteStore {
  VoiceNoteStore._();

  static const String _key = 'voice_notes_v1';

  static Future<Map<String, ({String path, int ms})>> _all() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, ({String path, int ms})>{};
      decoded.forEach((k, v) {
        if (v is Map) {
          final path = v['path']?.toString() ?? '';
          final ms = int.tryParse(v['ms']?.toString() ?? '') ?? 0;
          if (path.isNotEmpty) out[k.toString()] = (path: path, ms: ms);
        }
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  static Future<void> _write(Map<String, ({String path, int ms})> map) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = <String, dynamic>{};
    map.forEach((k, v) => encoded[k] = {'path': v.path, 'ms': v.ms});
    await prefs.setString(_key, jsonEncode(encoded));
  }

  static Future<({String path, int ms})?> get(String diaryId) async {
    final map = await _all();
    final hit = map[diaryId];
    if (hit == null) return null;
    if (!await File(hit.path).exists()) return null;
    return hit;
  }

  static Future<void> attach(String diaryId, String path, int ms) async {
    final map = await _all();
    map[diaryId] = (path: path, ms: ms);
    await _write(map);
  }

  static Future<void> remove(String diaryId) async {
    final map = await _all();
    final old = map.remove(diaryId);
    await _write(map);
    if (old != null) {
      try {
        final f = File(old.path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }
}
