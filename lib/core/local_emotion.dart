import 'dart:math' show max, min;

import '../domain/entities.dart';
import 'emotion_lexicon.dart';
import 'emotion_model.dart';
import 'emotion_scale.dart';

/// 词典单条记录：词、情绪类别、诊断权重、Russell 效价/唤醒常模。
class EmotionTerm {
  final String word;
  final String key;
  final double weight;
  final int valence;
  final int arousal;
  const EmotionTerm(this.word, this.key, this.weight, this.valence, this.arousal);
}

/// 本地离线情绪引擎（V3.8 · 心理学维度模型 + 中文分级词典 + 规则语言学）。
///
/// 与 V3.7 的关键差异（均有独立基准评测，见 test/emotion_benchmark_test.dart）：
/// 1. 词典 1184 条、25 类，坐标由类别 Russell 常模 + 强度档位移推导；
///    纯情境事件词剥离为 contextCues，不再「事件 = 情绪」；
/// 2. 程度副词同时调节证据权重与坐标拉伸，满足「极 > 很 > 有点」单调性；
/// 3. 否定 ≠ 反义词：奇数次否定让坐标向中性收缩并保留轻微负性偏移
///    （参照高志华等 2019 汉语否定情绪表征），偶数次否定复原；
///    仅对「威胁/高激活负向状态被解除」才映射到释放情绪，「不难过」不再变「释然」；
/// 4. 伪否定屏蔽（特别/别人/未来…）与中性复合词豁免，消除「困难」「积累」误伤；
/// 5. 危机词表分离「活着没意义」与泛化的「没有意义」，兼顾召回与误报；
/// 6. 统一 EmotionScale 四象限刻度，高唤醒正效价不再被说成「紧绷」。
///
/// 全程本地计算、零联网、零外发；所有常模为群体近似值，非临床诊断。
class LocalEmotion {
  LocalEmotion._();

  static final List<EmotionTerm> _terms = _buildTerms();
  static final Map<String, List<EmotionTerm>> _byFirstChar = _buildIndex();
  static final Map<String, List<DimensionCue>> _cueByFirstChar = _buildCueIndex();

  /// 危机高危信号（安全优先，但剔除「这件事没有意义」这类泛化误报）。
  static const List<String> crisisKeywords = [
    '不想活', '活不下去', '不想再活', '自杀', '轻生', '自伤', '伤害自己',
    '结束生命', '结束这一切', '了结自己', '了结这辈子', '割腕', '跳楼',
    '想死', '寻死', '厌世', '活着没意思', '活着没意义', '活着没有意义',
    '人生没有意义', '不如消失', '消失算了', '从这个世界上消失',
    '不想再撑', '不想撑了', '没有我更好', '不如没有我', '活着太累',
  ];

  /// 负向高激活状态被否定后，可合理对应的「解除 / 安定」情绪。
  /// 正向词或低唤醒负向词（如「不难过」「不累」）不在此列，避免臆造反向情绪。
  static const Map<String, String> releaseOpposites = {
    'anxiety': 'calm',
    'stress': 'restful',
    'fear': 'trust',
    'anger': 'calm',
    'irritability': 'calm',
    'guilt': 'relief',
    'shame': 'pride',
    'disgust': 'trust',
  };

  static List<EmotionTerm> _buildTerms() {
    final list = <EmotionTerm>[];
    for (final row in EmotionLexicon.rows) {
      final p = row.split('|');
      if (p.length != 5) continue;
      list.add(EmotionTerm(p[0], p[1], double.parse(p[2]), int.parse(p[3]), int.parse(p[4])));
    }
    // 长词优先，保证「睡不着」不会被更短的词拆散。
    list.sort((a, b) => b.word.length.compareTo(a.word.length));
    return List.unmodifiable(list);
  }

  static Map<String, List<EmotionTerm>> _buildIndex() {
    final map = <String, List<EmotionTerm>>{};
    for (final t in _terms) {
      final first = t.word.isEmpty ? '' : t.word[0];
      map.putIfAbsent(first, () => []).add(t);
    }
    return map;
  }

  static Map<String, List<DimensionCue>> _buildCueIndex() {
    final list = List<DimensionCue>.from(EmotionDimensionCues.dimensionCues)
      ..sort((a, b) => b.word.length.compareTo(a.word.length));
    final map = <String, List<DimensionCue>>{};
    for (final c in list) {
      map.putIfAbsent(c.word[0], () => []).add(c);
    }
    return map;
  }

  /// 只读词典快照，供词典质检与覆盖率评测使用。
  static List<EmotionTerm> get lexicon => _terms;

  static bool hasCrisisSignal(String text) {
    final lower = text.toLowerCase();
    return crisisKeywords.any(lower.contains);
  }

  /// 分句：按中文标点与转折词切分，供话语权重计算。
  static List<String> splitClauses(String content) {
    final raw = content.split(RegExp(r'[，,。！？!?；;、\n…～~]+'));
    final out = <String>[];
    for (final part in raw) {
      if (part.trim().isEmpty) continue;
      // 「不过」后接「气/去」（喘不过气、说不过去）是词内成分，不作转折切分。
      final pieces = part.split(
        RegExp(r'(?<=.)(?=但是|然而|可是|反而|后来|结果|只是|却|不过(?!气|去))'),
      );
      for (final p in pieces) {
        if (p.trim().isNotEmpty) out.add(p.trim());
      }
    }
    return out.isEmpty ? [content.trim()] : out;
  }

  static double _clauseWeight(String clause, int index, int total) {
    var w = 1.0;
    if (RegExp(r'但是|不过(?!气|去)|然而|可是|反而|后来|结果|只是|却|紧接着|随后|接下来')
        .hasMatch(clause)) {
      // 转折/后续分句承载「真正想说的当前状态」，应主导整体坐标。
      w *= 2.6;
    }
    if (RegExp(r'明明|却还是|却总|偏偏').hasMatch(clause)) w *= 1.25;
    // 意图（「本来打算好好休息」）不等于已发生的体验，降低其情绪证据权重。
    if (RegExp(r'本来打算|打算|想要|想好好|想先|正准备').hasMatch(clause) &&
        !RegExp(r'但是|不过(?!气|去)|然而|可是|反而|结果|却|紧接着').hasMatch(clause)) {
      w *= 0.55;
    }
    if (RegExp(r'^先|先是|起初|一开始').hasMatch(clause)) w *= 0.75;
    if (RegExp(r'以前|之前|原来|本来|刚开始|那时|上周|昨天|上午|早上|起初|先前|一个小时前')
        .hasMatch(clause)) {
      w *= 0.42;
    }
    if (RegExp(r'现在|此刻|今天|刚刚|这会儿|目前|这周|接下来')
        .hasMatch(clause)) {
      w *= 1.45;
    }
    if (RegExp(r'其实|说实话|老实说').hasMatch(clause)) w *= 1.2;
    if (RegExp(r'虽然|尽管|哪怕|纵然').hasMatch(clause)) w *= 0.8;
    if (total > 1) w *= (1.0 + 0.08 * index).clamp(1.0, 1.3).toDouble();
    return w.clamp(0.35, 3.0).toDouble();
  }

  /// 修饰语解析：伪否定屏蔽 → 奇偶否定计数 → 最近程度副词。
  /// 返回 (是否否定, 是否弱化否定, 证据权重倍率, 坐标拉伸倍率)。
  static (bool negated, bool soft, double weight, double coordScale) _modifiers(
    String clause,
    int start, {
    int minStart = 0,
    String term = '',
  }) {
    final windowStart = minStart > start - 6 ? minStart : (start >= 6 ? start - 6 : 0);
    var prefix = clause.substring(windowStart, start);

    // 伪否定词以等长空白替换，保留后续扫描索引。
    for (final p in EmotionLexicon.pseudoNegations) {
      prefix = prefix.replaceAll(p, ' ' * p.length);
    }

    // 否定词按「长词优先」贪心扫描，避免「没有」被拆成「没」+「有」产生双重计数。
    var negCount = 0;
    var soft = false;
    var idx = 0;
    while (idx < prefix.length) {
      String? matched;
      for (final n in EmotionLexicon.negations) {
        if (prefix.startsWith(n, idx)) {
          matched = n;
          break;
        }
      }
      if (matched == null) {
        idx++;
        continue;
      }
      // 词条自身已含该否定语素（如「不好意思」）时不重复计否定。
      if (term.startsWith(matched)) {
        idx += matched.length;
        continue;
      }
      negCount++;
      if (EmotionLexicon.softNegations.contains(matched)) soft = true;
      idx += matched.length;
    }

    // 程度副词取最靠近情绪词的一个，长词优先，杜绝 Map 遍历顺序依赖。
    double weight = 1.0;
    double coordScale = 1.0;
    for (var i = prefix.length - 1; i >= 0; i--) {
      String? matched;
      for (final key in EmotionLexicon.degrees.keys) {
        if (prefix.startsWith(key, i)) {
          matched = key;
          break;
        }
      }
      if (matched != null) {
        // 词条自带程度语素（如「有点期待」「特别焦虑」）时不再重复套外部程度副词，
        // 消除「有点 + 有点期待」的双重弱化与「特别 + 特别焦虑」的双重放大。
        if (term.startsWith(matched)) break;
        final pair = EmotionLexicon.degrees[matched]!;
        weight = pair[0];
        coordScale = pair[1];
        break;
      }
    }
    if (soft) weight *= 0.85;
    return (negCount.isOdd, soft, weight.clamp(0.4, 2.0), coordScale.clamp(0.6, 1.4));
  }

  static bool _inNeutralCompound(String clause, int index, int length) {
    // 词条本身即为中性豁免词时直接排除（修复 V3.7「困难」豁免失效）。
    final word = clause.substring(index, index + length);
    if (EmotionLexicon.neutralCompounds.contains(word)) return true;
    final left = index > 0 ? clause[index - 1] : '';
    final right = index + length < clause.length ? clause[index + length] : '';
    for (final compound in EmotionLexicon.neutralCompounds) {
      if (left.isNotEmpty && '$left$word'.contains(compound)) return true;
      if (right.isNotEmpty && '$word$right'.contains(compound)) return true;
    }
    return false;
  }

  static Map<String, double> detectEmotionScores(
    String content, {
    int moodScore = 3,
  }) {
    return assess(content, moodScore: moodScore).scores;
  }

  static Map<String, int> detectEmotions(String content) {
    final scores = detectEmotionScores(content);
    return {
      for (final e in scores.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value)))
        e.key: (e.value * 10).round(),
    };
  }

  /// 完整评估：返回坐标、证据强度、命中线索、情绪得分与最终解读。
  static EmotionAssessment assess(
    String content, {
    int moodScore = 3,
    List<String>? selectedEmotions,
    String? seed,
  }) {
    final crisis = hasCrisisSignal(content);
    final clauses = splitClauses(content);
    final scores = <String, double>{};
    final cues = <String>[];
    var vNum = 0.0;
    var aNum = 0.0;
    var weightSum = 0.0;

    for (var ci = 0; ci < clauses.length; ci++) {
      final clause = clauses[ci];
      final cw = _clauseWeight(clause, ci, clauses.length);
      final covered = <int>{};
      var i = 0;
      var lastMatchEnd = 0;
      while (i < clause.length) {
        final candidates = _byFirstChar[clause[i]];
        if (candidates == null) {
          i++;
          continue;
        }
        EmotionTerm? hit;
        for (final t in candidates) {
          if (clause.startsWith(t.word, i) && !_inNeutralCompound(clause, i, t.word.length)) {
            hit = t;
            break;
          }
        }
        if (hit == null) {
          i++;
          continue;
        }
        final (negated, soft, degree, coordScale) = _modifiers(
          clause,
          i,
          minStart: lastMatchEnd,
          term: hit.word,
        );
        final w = hit.weight * degree * cw;
        final double v;
        final double a;
        if (!negated) {
          // 程度副词按 Russell 方向放大/收缩坐标（不越过量表端点）。
          v = 50.0 + (hit.valence - 50.0) * coordScale;
          a = 45.0 + (hit.arousal - 45.0) * coordScale;
        } else {
          // 否定不等于反义词：向中性收缩并保留轻微负性偏移。
          final shiftV = soft ? 0.35 : 0.50;
          final shiftA = soft ? 0.20 : 0.25;
          v = 50.0 + (50.0 - hit.valence) * shiftV - (soft ? 1.0 : 2.0);
          a = 45.0 + (45.0 - hit.arousal) * shiftA;
        }
        vNum += v * w;
        aNum += a * w;
        weightSum += w;

        if (negated) {
          final release = releaseOpposites[hit.key];
          if (release != null) {
            scores[release] = (scores[release] ?? 0) + w * (soft ? 0.35 : 0.45);
          }
          if (cues.length < 6) cues.add('不${hit.word}');
        } else {
          scores[hit.key] = (scores[hit.key] ?? 0) + w;
          if (cues.length < 6 && !cues.contains(hit.word)) cues.add(hit.word);
        }
        i += hit.word.length;
        lastMatchEnd = i;
        for (var k = i - hit.word.length; k < i; k++) {
          covered.add(k);
        }
      }

      // 第二层：认知评价与躯体线索。权重低于显性情绪词，且不与已命中词条重叠，
      // 用于补足「没写情绪词，但写清了身体反应或事件评价」的日记表达。
      var j = 0;
      while (j < clause.length) {
        final cueCandidates = _cueByFirstChar[clause[j]];
        if (cueCandidates == null) {
          j++;
          continue;
        }
        DimensionCue? cue;
        for (final c in cueCandidates) {
          if (clause.startsWith(c.word, j)) {
            cue = c;
            break;
          }
        }
        if (cue == null) {
          j++;
          continue;
        }
        var overlaps = false;
        for (var k = j; k < j + cue.word.length; k++) {
          if (covered.contains(k)) {
            overlaps = true;
            break;
          }
        }
        if (overlaps) {
          j++;
          continue;
        }
        final w = cue.weight * cw;
        vNum += cue.valence * w;
        aNum += cue.arousal * w;
        weightSum += w;
        scores[cue.candidate] = (scores[cue.candidate] ?? 0) + w * 0.35;
        if (cues.length < 6 && !cues.contains(cue.word)) cues.add(cue.word);
        for (var k = j; k < j + cue.word.length; k++) {
          covered.add(k);
        }
        j += cue.word.length;
      }
    }

    final confidence = (weightSum / 3.0).clamp(0.0, 1.0).toDouble();
    final priorV = EmotionCatalog.valenceFromMood(moodScore).toDouble();
    const priorA = 45.0;
    // 证据充分时文本占 95%，有证据时向中性自评先验做贝叶斯收缩；
    // 文本无任何情绪线索时，用户自评（Affect Grid 式单条目测量）是唯一事实源，100% 采信。
    final wText = weightSum > 0 ? (0.40 + 0.55 * confidence) : 0.0;
    final double textV = weightSum > 0 ? vNum / weightSum : 50.0;
    final double textA = weightSum > 0 ? aNum / weightSum : priorA;
    var valence = (textV * wText + priorV * (1 - wText)).round().clamp(0, 100);
    var arousal = (textA * wText + priorA * (1 - wText)).round().clamp(0, 100);

    final chosen = <String>[
      ...?selectedEmotions?.where(EmotionCatalog.byKey.containsKey),
    ];

    final sortedScores = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    String primaryKey;
    final List<String> combined = <String>[];
    if (chosen.isNotEmpty) {
      primaryKey = chosen.first;
      combined.addAll(chosen);
      for (final e in sortedScores) {
        if (combined.length >= 3) break;
        if (!combined.contains(e.key)) combined.add(e.key);
      }
    } else if (sortedScores.isNotEmpty) {
      final top = sortedScores.first.value;
      // 最高分始终入选；绝对下限 0.55 只在存在更强候选时起过滤作用，
      // 避免「只有一个极弱命中」时候选被筛空导致崩溃。
      final threshold = top < 0.55 ? top : max(0.55, top * 0.35);
      for (final e in sortedScores) {
        if (combined.length >= 3) break;
        if (e.value >= threshold) combined.add(e.key);
      }
      primaryKey = combined.first;
    } else {
      primaryKey = weightSum > 0
          ? EmotionCatalog.fallbackByCoordinates(valence, arousal)
          : EmotionCatalog.fallbackKey(moodScore);
      combined.add(primaryKey);
    }

    final intensity = crisis
        ? 96
        : (18 +
                confidence * 22 +
                (valence - 50).abs() * 0.28 +
                (arousal - 45).abs() * 0.42)
            .round()
            .clamp(20, 96)
            .toInt();

    final String empathy;
    final String suggestion;
    if (crisis) {
      empathy = '读到这些，我很在意你此刻的感受，你不必一个人扛着。';
      suggestion =
          '请先联系身边信任的人，或拨打心理援助热线寻求及时支持，你值得被好好照顾。';
      primaryKey = 'need_support';
      valence = 8;
      arousal = 85;
      combined
        ..clear()
        ..add('need_support');
    } else {
      final script = EmotionCatalog.scriptFor(
        primaryKey,
        seed ?? '$content|$moodScore',
      );
      empathy = script[0];
      suggestion = script[1];
    }

    final analysis = AiAnalysis(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      diaryId: 'local-assessment',
      source: 'local',
      provider: 'local-rules',
      model: 'offline-v38-circumplex',
      emotionLabel: EmotionCatalog.labelOf(primaryKey),
      emotions: combined,
      valence: valence,
      arousal: arousal,
      intensity: intensity,
      empathyText: empathy,
      suggestionText: suggestion,
      riskFlag: crisis ? 1 : 0,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    return EmotionAssessment(
      analysis: analysis,
      scores: scores,
      cues: cues,
      confidence: confidence,
      coping: EmotionScale.copingLabel(valence, arousal),
      macroKey: _macroFor(valence, arousal, primaryKey),
    );
  }

  static String _macroFor(int valence, int arousal, String primaryKey) {
    final def = EmotionCatalog.byKey[primaryKey];
    if (def != null && EmotionCatalog.macroByKey.containsKey(def.macro)) {
      return def.macro;
    }
    return EmotionCatalog.macroFromCoordinates(valence, arousal);
  }

  static AiAnalysis estimate(
    String content,
    String diaryId, {
    int moodScore = 3,
    List<String>? selectedEmotions,
  }) {
    final a = assess(
      content,
      moodScore: moodScore,
      selectedEmotions: selectedEmotions,
      seed: '$content|$diaryId',
    );
    return AiAnalysis(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      diaryId: diaryId,
      source: a.analysis.source,
      provider: a.analysis.provider,
      model: a.analysis.model,
      emotionLabel: a.analysis.emotionLabel,
      emotions: a.analysis.emotions,
      valence: a.analysis.valence,
      arousal: a.analysis.arousal,
      intensity: a.analysis.intensity,
      empathyText: a.analysis.empathyText,
      suggestionText: a.analysis.suggestionText,
      riskFlag: a.analysis.riskFlag,
      createdAt: a.analysis.createdAt,
    );
  }
}

/// 完整的本地情绪评估结果，供编辑器与解读卡片展示「为什么这么判断」。
class EmotionAssessment {
  final AiAnalysis analysis;
  final Map<String, double> scores;
  final List<String> cues;
  final double confidence;
  final String coping;
  final String macroKey;

  const EmotionAssessment({
    required this.analysis,
    required this.scores,
    required this.cues,
    required this.confidence,
    required this.coping,
    required this.macroKey,
  });

  /// 与解读卡片 `analysis.emotions` 完全一致的推荐词，编辑页应使用此字段，
  /// 避免 V3.7「已选 3 个词但解读只认 1 个」的分歧。
  List<String> get suggestedEmotions => analysis.emotions.take(3).toList();

  /// 全部命中类别按诊断得分排序（含低于阈值的噪声候选，仅用于调试与评测）。
  List<String> get topEmotions {
    final sorted = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(3).map((e) => e.key).toList();
  }
}

/// 便捷函数：把任意坐标夹到 0~100。
double clamp100(double x) => min(100.0, max(0.0, x));
