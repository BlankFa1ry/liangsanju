import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 「我的有效工具」本地轻反馈（V3.6）：只记「用过几次」与「对我有用几次」，
/// 不打分、不上传、不生成天数连胜或排名，遵循简单温和的初心。
class ExerciseFeedback {
  final Map<String, int> used;
  final Map<String, int> helpful;

  const ExerciseFeedback({
    this.used = const {},
    this.helpful = const {},
  });

  static const _prefUsed = 'xg_exercise_used';
  static const _prefHelpful = 'xg_exercise_helpful';

  static Future<ExerciseFeedback> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ExerciseFeedback(
      used: _decode(prefs.getString(_prefUsed)),
      helpful: _decode(prefs.getString(_prefHelpful)),
    );
  }

  static Map<String, int> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is int)
            entry.key as String: entry.value as int,
      };
    } catch (_) {
      return const {};
    }
  }

  /// 记录一次练习完成；[markedHelpful] 为真时额外计入「对我有用」。
  Future<ExerciseFeedback> record(
    String key, {
    bool markedHelpful = false,
  }) async {
    final nextUsed = Map<String, int>.from(used);
    final nextHelpful = Map<String, int>.from(helpful);
    nextUsed[key] = (nextUsed[key] ?? 0) + 1;
    if (markedHelpful) {
      nextHelpful[key] = (nextHelpful[key] ?? 0) + 1;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUsed, jsonEncode(nextUsed));
    await prefs.setString(_prefHelpful, jsonEncode(nextHelpful));
    return ExerciseFeedback(used: nextUsed, helpful: nextHelpful);
  }
}
