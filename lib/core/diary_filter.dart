import '../domain/entities.dart';
import 'emotion_model.dart';

/// 日记筛选与全文检索纯函数（V3.2），与状态层解耦便于单元测试。
class DiaryFilter {
  DiaryFilter._();

  static List<Diary> apply(
    List<Diary> diaries, {
    String query = '',
    int? moodScore,
    String? tag,
    String? emotion,
  }) {
    final q = query.trim().toLowerCase();
    var list = diaries;
    if (q.isNotEmpty) {
      list = list
          .where(
            (d) =>
                d.content.toLowerCase().contains(q) ||
                d.tags.any((t) => t.toLowerCase().contains(q)) ||
                d.emotions.any(
                  (e) => EmotionCatalog.labelOf(e).toLowerCase().contains(q),
                ),
          )
          .toList();
    }
    if (moodScore != null) {
      list = list.where((d) => d.moodScore == moodScore).toList();
    }
    if (tag != null && tag.isNotEmpty) {
      list = list.where((d) => d.tags.contains(tag)).toList();
    }
    if (emotion != null && emotion.isNotEmpty) {
      // V3.3：时间轴筛选收敛为 4 个大方向（light/heavy/tense/slow），
      // 按情绪所属 macro 匹配；旧日记无情绪标签时按 Russell 坐标兜底。
      // 仍兼容传入具体情绪 key 的历史调用。
      final isMacro = EmotionCatalog.macroByKey.containsKey(emotion);
      list = list.where((d) {
        if (!isMacro) return d.emotions.contains(emotion);
        if (d.emotions.isNotEmpty) {
          return d.emotions.any(
            (e) => EmotionCatalog.byKey[e]?.macro == emotion,
          );
        }
        return EmotionCatalog.macroFromCoordinates(
          d.valence ?? EmotionCatalog.valenceFromMood(d.moodScore),
          d.arousal ?? 45,
        ) == emotion;
      }).toList();
    }
    return list;
  }
}
