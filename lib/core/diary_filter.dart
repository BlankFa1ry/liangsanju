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
      list = list.where((d) => d.emotions.contains(emotion)).toList();
    }
    return list;
  }
}
