import 'dart:math';

import '../domain/entities.dart';
import 'emotion_model.dart';
import 'emotion_scale.dart';
import 'local_emotion.dart';
import 'self_understanding.dart';

/// V3.8.1「这一阶段的你」：本地确定性聚合，不是性格测试、不是人格标签。
///
/// 设计边界：
/// - 只用本机日记与本地情绪引擎（V3.8 事实源）计算，零联网、零 AI 参与；
/// - 窗口固定为最近 28 天且至少 3 篇，样本不足时不硬编结论；
/// - 文案采用「这一阶段的状态」措辞，明确「会变、不是定义你」；
/// - 输出的 [aiContextCard] 是用户可见、可关闭的「近期心境卡」，
///   仅在用户显式授权 AI 解读时作为语境附带，且强制标注「系统统计，非用户原话」。
class PhaseProfile {
  static const int windowDays = 28;
  static const int minDiaries = 3;

  final int diaryCount;
  final String rangeLabel;
  final int avgValence;
  final int avgArousal;
  final double valenceSwing;
  final String quadrant;
  final List<String> topEmotions;
  final List<String> topScenes;
  final List<String> topPeriods;
  final int riskCount;
  final String summary;
  final String aiContextCard;

  bool get isMature => diaryCount >= minDiaries;

  const PhaseProfile({
    required this.diaryCount,
    required this.rangeLabel,
    required this.avgValence,
    required this.avgArousal,
    required this.valenceSwing,
    required this.quadrant,
    required this.topEmotions,
    required this.topScenes,
    required this.topPeriods,
    required this.riskCount,
    required this.summary,
    required this.aiContextCard,
  });

  factory PhaseProfile.empty({required int diaryCount}) => PhaseProfile(
        diaryCount: diaryCount,
        rangeLabel: '最近 $windowDays 天',
        avgValence: 50,
        avgArousal: 45,
        valenceSwing: 0,
        quadrant: EmotionScale.quadrant(50, 45),
        topEmotions: const [],
        topScenes: const [],
        topPeriods: const [],
        riskCount: 0,
        summary: '再写几篇日记，就能看到这一阶段的自己。',
        aiContextCard: '',
      );

  factory PhaseProfile.fromDiaries(
    List<Diary> diaries, {
    DateTime? now,
    int windowDays = windowDays,
  }) {
    final anchor = now ?? DateTime.now();
    final start = DateTime(anchor.year, anchor.month, anchor.day)
        .subtract(Duration(days: windowDays - 1))
        .millisecondsSinceEpoch;
    final end = DateTime(anchor.year, anchor.month, anchor.day, 23, 59, 59, 999)
        .millisecondsSinceEpoch;
    final items = diaries
        .where((d) => d.createdAt >= start && d.createdAt <= end)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (items.length < minDiaries) {
      return PhaseProfile.empty(diaryCount: items.length);
    }

    final valences = <double>[];
    final arousals = <double>[];
    final emotionCounts = <String, int>{};
    final sceneCounts = <String, int>{};
    final periodCounts = <String, int>{};
    var risk = 0;

    for (final d in items) {
      final v = (d.valence ?? EmotionCatalog.valenceFromMood(d.moodScore)).toDouble();
      final a = (d.arousal ?? 45).toDouble();
      valences.add(v);
      arousals.add(a);
      for (final key in SelfUnderstanding.emotionsOf(d)) {
        final label = EmotionCatalog.labelOf(key);
        emotionCounts[label] = (emotionCounts[label] ?? 0) + 1;
      }
      for (final scene in SelfUnderstanding.scenesOf(d)) {
        sceneCounts[scene] = (sceneCounts[scene] ?? 0) + 1;
      }
      final hour = d.createdTime.hour;
      final period = hour < 6
          ? '深夜'
          : (hour < 11 ? '清晨' : (hour < 18 ? '白天' : '夜晚'));
      periodCounts[period] = (periodCounts[period] ?? 0) + 1;
      if (LocalEmotion.hasCrisisSignal(d.content)) risk++;
    }

    final avgV = valences.reduce((a, b) => a + b) / valences.length;
    final avgA = arousals.reduce((a, b) => a + b) / arousals.length;
    final variance =
        valences.map((v) => pow(v - avgV, 2)).reduce((a, b) => a + b) /
            valences.length;
    final swing = sqrt(variance);
    final avgVi = avgV.round().clamp(0, 100);
    final avgAi = avgA.round().clamp(0, 100);
    final topEmotions = _top(emotionCounts, 3);
    final topScenes = _top(sceneCounts, 3);
    final topPeriods = _top(periodCounts, 2);

    final first = items.first.createdTime;
    final last = items.last.createdTime;
    final rangeLabel = '${first.month}月${first.day}日–${last.month}月${last.day}日';

    final parts = <String>[
      '近 $windowDays 天记下 ${items.length} 篇，'
          '${EmotionScale.comfortWord(avgVi)}、'
          '${EmotionScale.energyWord(avgVi, avgAi)}',
      if (topEmotions.isNotEmpty)
        '最常出现「${topEmotions.join('」「')}」',
      if (topScenes.isNotEmpty)
        '常与「${topScenes.join('」「')}」一起出现',
      if (topPeriods.isNotEmpty) '多在${topPeriods.join('、')}写下',
    ];
    final summary = '${parts.join('；')}。'
        '这只是这一阶段的切片，会随日子慢慢变化，不是对你的定义。';

    final swingWord = swing >= 18 ? '起伏较明显' : (swing >= 9 ? '有些波动' : '比较平稳');
    final cardParts = <String>[
      '【近期心境卡 · 系统统计，非用户原话】'
          '近 $windowDays 天共 ${items.length} 篇，'
          '平均心里感受 $avgVi/100（${EmotionScale.comfortWord(avgVi)}），'
          '身体节奏 $avgAi/100（${EmotionScale.energyWord(avgVi, avgAi)}），'
          '心里起伏$swingWord',
      if (topEmotions.isNotEmpty) '常见情绪：${topEmotions.join('、')}',
      if (topScenes.isNotEmpty) '常见场景：${topScenes.join('、')}',
      if (risk > 0) '近期有 $risk 篇触发本地危机信号，请优先温和回应',
    ];
    final card = '${cardParts.join('；')}。'
        '仅作理解语境，不代表用户此刻感受，不得据此推断性格或引用为用户原话。';

    return PhaseProfile(
      diaryCount: items.length,
      rangeLabel: rangeLabel,
      avgValence: avgVi,
      avgArousal: avgAi,
      valenceSwing: swing,
      quadrant: EmotionScale.quadrant(avgVi, avgAi),
      topEmotions: topEmotions,
      topScenes: topScenes,
      topPeriods: topPeriods,
      riskCount: risk,
      summary: summary,
      aiContextCard: card,
    );
  }

  static List<String> _top(Map<String, int> counts, int limit) {
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final c = b.value.compareTo(a.value);
        return c != 0 ? c : a.key.compareTo(b.key);
      });
    return sorted.take(limit).map((e) => e.key).toList();
  }
}
