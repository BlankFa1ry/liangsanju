import '../domain/entities.dart';
import 'emotion_model.dart';
import 'regulation.dart';

/// V3.6「会照顾自己」纯本地逻辑：此刻三步、三分钟写作引导、我的有效工具排序。
///
/// 全部为确定性计算，零联网、零 AI 依赖：
/// - 三步串起「调节身体 → 一句贴合的共情 → 记下此刻」，动作与 RegulationCatalog 一致；
/// - 写作引导默认折叠，点一下只把问题插入正文，不强制填写；
/// - 工具排序只依据用户自己轻点过「对我有用」的记录，不打分、不排名、不打卡。
class SelfCare {
  SelfCare._();

  /// 三分钟写作引导的三问（情绪粒度 + 行为激活的白话版）。
  static const List<String> writingPrompts = [
    '发生了什么？只写事实就好…',
    '身体哪里最紧、最累，或最想松一口气？',
    '接下来 3 分钟，能做的一件小事是什么？',
  ];

  /// 此刻三步：按最近一篇日记的坐标与情绪生成可执行的三步。
  static ({
    String exerciseKey,
    String exerciseTitle,
    String empathy,
    String reason,
  }) threeSteps(Diary? latest) {
    final valence = latest?.valence ??
        EmotionCatalog.valenceFromMood(latest?.moodScore ?? 3);
    final arousal = latest?.arousal ?? 45;
    final rec = RegulationCatalog.recommend(valence: valence, arousal: arousal);
    final exercise = RegulationCatalog.byKey(rec.key);
    final emotionKey = latest == null || latest.emotions.isEmpty
        ? null
        : latest.emotions.first;
    final empathy = emotionKey != null && EmotionCatalog.byKey.containsKey(emotionKey)
        ? EmotionCatalog.scriptFor(emotionKey, latest!.id).first
        : '先不用急着弄明白自己，花几分钟陪陪身体就好。';
    return (
      exerciseKey: rec.key,
      exerciseTitle: exercise?.title ?? '4-7-8 放松呼吸',
      empathy: empathy,
      reason: rec.reason,
    );
  }

  /// 按「对我有用」次数排序练习；未标记者保持原有顺序，不制造排名压力。
  static List<RegulationExercise> rankExercises(
    List<RegulationExercise> source,
    Map<String, int> helpful,
  ) {
    final indexed = source.asMap().entries.toList();
    indexed.sort((a, b) {
      final ha = helpful[a.value.key] ?? 0;
      final hb = helpful[b.value.key] ?? 0;
      if (ha != hb) return hb.compareTo(ha);
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  /// 练习卡上的轻量个人化标签（无记录时返回 null，不显示任何数字考评）。
  static String? toolBadge(
    String key,
    Map<String, int> helpful,
    Map<String, int> used,
  ) {
    if ((helpful[key] ?? 0) > 0) return '你标记过有用';
    final count = used[key] ?? 0;
    return count > 0 ? '用过 $count 次' : null;
  }
}
