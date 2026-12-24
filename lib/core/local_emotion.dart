import 'dart:math' show max;

import '../domain/entities.dart';
import 'emotion_model.dart';

/// 词典单条记录：词、情绪类别、诊断权重、Russell 效价/唤醒常模。
class EmotionTerm {
  final String word;
  final String key;
  final double weight;
  final int valence;
  final int arousal;
  const EmotionTerm(this.word, this.key, this.weight, this.valence, this.arousal);
}

/// 本地离线情绪引擎（V3 · 计算语言学 + 心理学维度模型）。
///
/// 不是「关键词计数 + 固定文案」的噱头，而是基于以下可验证机制：
/// 1. 维度常模词典：每个词条目同时携带 Plutchik/日常类别、诊断权重、
///    Russell Valence(效价) 与 Arousal(唤醒度) 常模，参考 ANEW 与中文情感词汇本体库的建模思路；
/// 2. 分句与话语权重：按标点/转折切分，转折后、当前时段加权，过去时段降权；
/// 3. 程度副词与否定：程度副词 scaling（「特别」×1.45、「有点」×0.65），
///    否定词窗口翻转效价并映射到反向情绪（「不焦虑」→ 平静，「不开心」→ 难过）；
/// 4. 文本主导融合：证据充足时文本占 85% 权重，证据不足时以自评分为贝叶斯先验；
/// 5. 应对策略映射：按 Lazarus 认知评价与 Gross 调节模型，把二维象限落到具体建议。
///
/// 全程本地计算、零联网、零外发。
class LocalEmotion {
  LocalEmotion._();

  /// 词条格式：词|情绪key|诊断权重|效价常模(0~100)|唤醒常模(0~100)
  /// 常模值为中文日常语境下的近似 Russell 坐标，非医学量表分数。
  static const List<String> _lexiconRows = [
    // ── 轻快：开心 / 满足 / 感恩 / 释然 / 期待 / 自豪 / 意外 ──
    '开心|joy|1.5|88|68', '高兴|joy|1.4|86|66', '快乐|joy|1.5|88|70',
    '幸福|joy|1.5|92|60', '雀跃|joy|1.5|90|86', '太好了|joy|1.4|88|76',
    '真棒|joy|1.3|85|70', '美滋滋|joy|1.4|86|62', '欣喜|joy|1.4|88|74',
    '欢快|joy|1.3|86|72', '愉悦|joy|1.4|86|64', '笑出声|joy|1.4|86|74',
    '笑出来|joy|1.3|85|70', '哈哈|joy|1.1|84|66', '好开心|joy|1.5|90|72',
    '心情不错|joy|1.3|78|50', '心情好|joy|1.2|80|54', '亮起来|joy|1.1|80|56',
    '满足|contentment|1.4|80|40', '知足|contentment|1.4|78|34',
    '心满意足|contentment|1.5|84|40', '挺好的|contentment|1.1|72|36',
    '还不错|contentment|1.0|70|38', '舒坦|contentment|1.3|78|32',
    '惬意|contentment|1.3|80|30', '圆满|contentment|1.3|82|42',
    '感谢|gratitude|1.4|84|40', '谢谢|gratitude|1.4|84|42',
    '感恩|gratitude|1.5|86|38', '被照顾|gratitude|1.3|80|36',
    '被帮助|gratitude|1.3|80|40', '幸运|gratitude|1.3|82|50',
    '珍惜|gratitude|1.3|82|36', '感动|gratitude|1.4|82|58',
    '有人惦记|gratitude|1.4|84|38', '暖心|gratitude|1.4|84|40',
    '释然|relief|1.6|78|26', '松了口气|relief|1.6|78|28',
    '松一口气|relief|1.6|78|28', '松了一大口气|relief|1.7|80|26',
    '终于|relief|1.1|72|40',
    '放下了|relief|1.4|76|24', '没事了|relief|1.4|76|30',
    '轻松了|relief|1.4|78|30', '过去了|relief|1.2|72|26',
    '踏实了|relief|1.3|76|26', '放心了|relief|1.4|78|28',
    '熬过来了|relief|1.4|74|34', '不用再|relief|1.0|70|30',
    '期待|anticipation|1.4|74|74', '盼着|anticipation|1.3|74|68',
    '盼|anticipation|1.0|72|66', '打算|anticipation|0.9|68|64',
    '计划|anticipation|0.9|66|62', '准备|anticipation|0.8|64|60',
    '有盼头|anticipation|1.4|80|70', '跃跃欲试|anticipation|1.4|80|78',
    '等不及|anticipation|1.3|76|86', '马上就要|anticipation|1.1|74|76',
    '自豪|pride|1.5|80|62', '骄傲|pride|1.4|80|64',
    '我做到了|pride|1.5|84|68', '做到了|pride|1.3|80|62',
    '完成了|pride|1.2|76|54', '成就感|pride|1.5|84|66',
    '没白费|pride|1.3|78|52', '干得漂亮|pride|1.4|84|68',
    '没想到|surprise|1.3|52|88', '居然|surprise|1.2|50|86',
    '竟然|surprise|1.2|50|86', '意外|surprise|1.3|50|84',
    '惊讶|surprise|1.4|52|90', '猝不及防|surprise|1.4|42|92',
    '出乎意料|surprise|1.4|50|88', '吓一跳|surprise|1.2|44|90',

    // ── 慢下来：平静 / 踏实 / 松弛 ──
    '平静|calm|1.5|62|18', '安静|calm|1.2|62|16',
    '松弛|restful|1.5|70|14', '放松|restful|1.4|70|18',
    '舒缓|restful|1.3|70|16', '宁静|calm|1.4|64|14',
    '自在|calm|1.3|70|22', '平稳|calm|1.2|62|20',
    '慢慢|calm|0.7|62|16', '不急|calm|0.8|64|18',
    '从容|calm|1.3|68|24', '心安|calm|1.3|68|20',
    '静下来|calm|1.3|64|14', '平和|calm|1.4|66|18',
    '安心|trust|1.4|74|34', '踏实|trust|1.5|74|36',
    '放心|trust|1.3|74|32', '相信|trust|1.2|74|38',
    '可靠|trust|1.2|72|32', '温暖|trust|1.3|78|34',
    '被接住|trust|1.4|78|32', '信赖|trust|1.3|76|34',
    '有依靠|trust|1.4|76|32', '被理解|trust|1.4|76|38',
    '被支持|trust|1.4|76|38', '有底气|trust|1.3|76|44',
    '稳稳的|trust|1.3|74|28', '放空|restful|1.4|70|12',
    '歇着|restful|1.2|68|14', '休息|restful|1.1|68|14',
    '充电|restful|1.2|70|20', '懒洋洋|restful|1.3|72|12',
    '慢悠悠|restful|1.3|72|14', '什么都不想|restful|1.3|68|12',
    '放慢|restful|1.2|68|14', '舒舒服服|restful|1.3|76|16',
    '眯一会儿|restful|1.2|70|12',

    // ── 有点沉：难过 / 委屈 / 孤独 / 内疚 / 失落 / 疲惫 / 麻木 / 想念 ──
    '难过|sadness|1.6|18|28', '悲伤|sadness|1.6|16|26',
    '伤心|sadness|1.5|18|32', '低落|sadness|1.5|20|22',
    '失落|disappointment|1.4|24|34', '哭|sadness|1.4|18|44',
    '眼泪|sadness|1.3|18|42', '想哭|sadness|1.5|18|40',
    '心酸|sadness|1.4|22|30', '沮丧|sadness|1.5|20|28',
    '沉甸甸|sadness|1.3|22|22', '心里一沉|sadness|1.4|20|30',
    '难受|sadness|1.3|22|38', '遗憾|sadness|1.2|28|26',
    '哽咽|sadness|1.4|18|42', '掉眼泪|sadness|1.4|18|40',
    '委屈|wronged|1.6|26|46', '被误解|wronged|1.5|24|48',
    '冤|wronged|1.3|24|46', '憋屈|wronged|1.5|22|50',
    '不被理解|wronged|1.4|24|42', '误解|wronged|1.2|28|44',
    '不公平|wronged|1.4|20|58', '被冤枉|wronged|1.5|22|52',
    '被否定|wronged|1.4|24|50', '不被看见|wronged|1.3|26|36',
    '背锅|wronged|1.4|22|54',
    '孤独|lonely|1.6|22|24', '孤单|lonely|1.5|22|24',
    '一个人|lonely|0.8|30|24', '空落落|lonely|1.4|22|20',
    '寂寞|lonely|1.5|20|22', '想有人陪|lonely|1.5|28|30',
    '没人说话|lonely|1.4|22|22', '孤零零|lonely|1.5|20|20',
    '没人懂|lonely|1.3|24|26',
    '内疚|guilt|1.5|24|54', '愧疚|guilt|1.5|24|52',
    '对不起|guilt|1.3|26|50', '自责|guilt|1.5|22|56',
    '后悔|guilt|1.4|24|54', '抱歉|guilt|1.2|26|48',
    '没做好|guilt|1.3|26|48', '亏欠|guilt|1.4|24|46',
    '不该|guilt|1.1|26|52', '怪自己|guilt|1.5|22|56',
    '拖累|guilt|1.3|24|48',
    '失望|disappointment|1.5|24|34', '落空|disappointment|1.4|24|30',
    '没达到|disappointment|1.2|26|36', '不如意|disappointment|1.2|28|30',
    '白费|disappointment|1.3|24|40', '事与愿违|disappointment|1.4|24|34',
    '没选上|disappointment|1.3|24|34', '没通过|disappointment|1.3|24|38',
    '被拒|disappointment|1.3|24|42', '落选|disappointment|1.3|24|34',
    '没等到|disappointment|1.3|26|30',
    '累|fatigue|1.3|32|15', '疲惫|fatigue|1.5|30|14',
    '困|fatigue|1.1|34|12', '没力气|fatigue|1.4|30|14',
    '乏力|fatigue|1.4|30|14', '熬|fatigue|1.2|28|38',
    '精疲力尽|fatigue|1.6|26|16', '倦怠|fatigue|1.5|28|14',
    '撑不住|fatigue|1.4|22|50', '心累|fatigue|1.5|28|26',
    '打不起精神|fatigue|1.4|28|14', '加班|fatigue|1.1|32|46',
    '熬夜|fatigue|1.2|30|36', '没睡好|fatigue|1.2|30|26',
    '睡不够|fatigue|1.2|30|18', '耗尽|fatigue|1.5|24|18',
    '电量见底|fatigue|1.4|26|16', '太忙|stress|1.0|30|66',
    '麻木|numb|1.6|28|12', '没感觉|numb|1.4|28|12',
    '空空的|numb|1.3|26|14', '提不起劲|numb|1.5|28|14',
    '提不起兴趣|numb|1.4|28|14', '无感|numb|1.3|30|12',
    '呆呆的|numb|1.2|30|12', '没波澜|numb|1.3|32|12',
    '不想动|numb|1.3|28|12', '无所谓|numb|1.0|36|16',
    '想念|nostalgia|1.4|46|26', '怀念|nostalgia|1.5|46|24',
    '想起|nostalgia|1.0|48|28', '回忆|nostalgia|1.1|50|24',
    '惦记|nostalgia|1.3|50|28', '想家|nostalgia|1.4|44|26',
    '思乡|nostalgia|1.4|44|24', '故人|nostalgia|1.2|46|22',

    // ── 绷着：焦虑 / 压力 / 害怕 / 生气 / 烦躁 / 反感 / 难为情 ──
    '焦虑|anxiety|1.6|20|84', '紧张|anxiety|1.3|28|78',
    '紧绷|stress|1.5|24|80', '心里发紧|anxiety|1.5|20|84',
    '睡不着|anxiety|1.4|24|72', '失眠|anxiety|1.4|24|68',
    '心烦|irritability|1.3|26|68', '坐立不安|anxiety|1.5|20|86',
    '纠结|anxiety|1.2|30|68', '内耗|anxiety|1.4|22|74',
    '着急|anxiety|1.3|26|80', '忙不过来|stress|1.4|24|82',
    '担心|anxiety|1.3|26|74', '怕来不及|anxiety|1.4|20|84',
    '慌神|anxiety|1.4|20|88', '思绪乱|anxiety|1.3|24|80',
    '停不下来|anxiety|1.2|26|82', '反复想|anxiety|1.3|22|78',
    '胡思乱想|anxiety|1.4|22|80', '心慌|anxiety|1.5|20|86',
    '提心吊胆|anxiety|1.5|18|86', '不安|anxiety|1.3|24|74',
    '压力|stress|1.5|24|80', '绷着|stress|1.4|24|78',
    '扛着|stress|1.3|26|72', '负荷|stress|1.3|26|70',
    '截止|stress|1.1|28|76', '赶不上|stress|1.3|22|82',
    '太多事|stress|1.2|26|78', '忙乱|stress|1.3|26|78',
    '焦头烂额|stress|1.5|20|88', '应接不暇|stress|1.4|22|84',
    '被催|stress|1.2|24|80', '顶不住|stress|1.4|20|82',
    '喘不过气|stress|1.5|18|86', '困难|stress|1.1|28|64',
    '害怕|fear|1.6|14|86', '恐惧|fear|1.6|12|90',
    '慌|fear|1.2|18|86', '惊恐|fear|1.5|12|92',
    '忐忑|fear|1.4|24|76', '不敢|fear|1.1|22|74',
    '发怵|fear|1.4|20|80', '怕出事|fear|1.4|16|86',
    '怕搞砸|fear|1.4|18|86', '怕失败|fear|1.4|18|84',
    '吓到|fear|1.3|20|90',
    '生气|anger|1.6|16|88', '愤怒|anger|1.6|14|92',
    '气死|anger|1.5|14|92', '恼火|anger|1.5|18|86',
    '火大|anger|1.5|16|88', '发火|anger|1.5|14|92',
    '暴躁|anger|1.4|18|88', '凭什么|anger|1.4|18|82',
    '不可理喻|anger|1.3|20|78', '气人|anger|1.4|18|84',
    '想发火|anger|1.5|16|88', '火冒三丈|anger|1.5|12|94',
    '气得|anger|1.3|16|86', '忍不了|anger|1.3|18|86',
    '烦躁|irritability|1.5|28|74', '烦|irritability|1.2|30|70',
    '心浮气躁|irritability|1.4|28|76', '不耐烦|irritability|1.4|28|74',
    '一点就炸|irritability|1.4|22|86', '易怒|irritability|1.5|24|82',
    '烦恼|irritability|1.3|28|70',
    '没耐心|irritability|1.3|30|72', '烦死了|irritability|1.4|24|80',
    '讨厌|disgust|1.4|16|56', '恶心|disgust|1.5|12|62',
    '反感|disgust|1.4|18|56', '腻|disgust|1.1|22|48',
    '排斥|disgust|1.4|18|58', '糟心|disgust|1.3|20|58',
    '受不了|disgust|1.2|18|68', '不想碰|disgust|1.3|20|52',
    '看不惯|disgust|1.3|20|58', '别扭|disgust|1.2|26|50',
    '不舒服|disgust|1.0|24|48', '反胃|disgust|1.4|14|60',
    '难为情|shame|1.5|22|64', '羞愧|shame|1.5|20|66',
    '丢脸|shame|1.5|18|68', '尴尬|shame|1.4|24|68',
    '出丑|shame|1.4|20|70', '不好意思|shame|1.2|26|58',
    '难堪|shame|1.4|20|66', '脸红|shame|1.2|28|62',
    '窘|shame|1.2|24|64',
  ];

  static final List<EmotionTerm> _terms = _buildTerms();
  static final Map<String, List<EmotionTerm>> _byFirstChar = _buildIndex();

  /// 容易与单字情绪词混淆的中性复合词（最长匹配后仍作豁免）。
  static const List<String> _neutralCompounds = [
    '积累', '累积', '累计', '累加', '累赘', '困难', '困惑', '困住',
    '麻烦', '烦琐', '怕人', '哭笑不得',
  ];

  static List<EmotionTerm> _buildTerms() {
    final list = <EmotionTerm>[];
    for (final row in _lexiconRows) {
      final p = row.split('|');
      if (p.length != 5) continue;
      list.add(EmotionTerm(p[0], p[1], double.parse(p[2]), int.parse(p[3]), int.parse(p[4])));
    }
    // 长词优先，保证「睡不着」不会被「睡」或「不着」拆散。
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

  /// 否定词表（长词优先）。刻意不放单字「别 / 无 / 未」，
  /// 避免「特别」「未来」「无论」被误判为否定。
  static const List<String> _negations = [
    '一点也不', '一点都不', '毫不', '并不', '不算', '不完全', '没有',
    '没那么', '不太', '不再', '不是', '别担心', '别怕', '别急',
    '别难过', '未曾', '未必', '无需', '无须', '不', '没',
  ];
  static const List<String> _softNegations = ['不算', '不完全', '不太', '没那么'];

  static const Map<String, double> _degrees = {
    '特别': 1.45, '非常': 1.45, '极其': 1.5, '超级': 1.45,
    '格外': 1.35, '相当': 1.3, '太': 1.35, '很': 1.2,
    '挺': 1.2, '最': 1.5, '好': 1.15, '有点': 0.65,
    '有些': 0.65, '稍微': 0.6, '略微': 0.6, '一点点': 0.6,
    '略': 0.6, '稍': 0.6,
  };

  static const List<String> crisisKeywords = [
    '不想活', '活不下去', '自杀', '轻生', '自伤', '伤害自己', '结束生命',
    '没有意义', '活着没意思', '想死', '了结', '割腕', '跳楼',
  ];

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
      final pieces = part.split(RegExp(r'(?<=.)(?=但是|不过|然而|可是|反而|后来|结果|只是|却)'));
      for (final p in pieces) {
        if (p.trim().isNotEmpty) out.add(p.trim());
      }
    }
    return out.isEmpty ? [content.trim()] : out;
  }

  static double _clauseWeight(String clause, int index, int total) {
    var w = 1.0;
    if (RegExp(r'但是|不过|然而|可是|反而|后来|结果|只是|却').hasMatch(clause)) {
      w *= 1.7;
    }
    if (RegExp(r'以前|之前|原来|本来|刚开始|那时|上周|昨天').hasMatch(clause)) {
      w *= 0.5;
    }
    if (RegExp(r'现在|此刻|今天|刚刚|这会儿|目前|这周').hasMatch(clause)) {
      w *= 1.3;
    }
    if (RegExp(r'其实|说实话|老实说').hasMatch(clause)) {
      w *= 1.2;
    }
    // 后句通常承载「真正想说的」，轻微递增加权，上限 1.3。
    if (total > 1) w *= (1.0 + 0.08 * index).clamp(1.0, 1.3).toDouble();
    return w;
  }

  static (bool negated, bool soft, double degree) _modifiers(
    String clause,
    int start, {
    int minStart = 0,
  }) {
    final windowStart = minStart > start - 4 ? minStart : (start >= 4 ? start - 4 : 0);
    final prefix = clause.substring(windowStart, start);
    final window = prefix;
    var negated = false;
    var soft = false;
    for (final n in _negations) {
      if (window.contains(n)) {
        negated = true;
        soft = _softNegations.contains(n);
        break;
      }
    }
    double degree = 1.0;
    final degWindow = prefix.length > 3 ? prefix.substring(prefix.length - 3) : prefix;
    for (final entry in _degrees.entries) {
      if (degWindow.contains(entry.key)) {
        degree = entry.value;
        break;
      }
    }
    return (negated, soft, degree);
  }

  static bool _inNeutralCompound(String clause, int index, int length) {
    final left = index > 0 ? clause[index - 1] : '';
    final right = index + length < clause.length ? clause[index + length] : '';
    for (final compound in _neutralCompounds) {
      if (left.isNotEmpty && '$left${clause.substring(index, index + length)}'.contains(compound)) {
        return true;
      }
      if (right.isNotEmpty && '${clause.substring(index, index + length)}$right'.contains(compound)) {
        return true;
      }
    }
    return false;
  }

  /// 识别文本命中的情绪类别及加权得分（供编辑器/统计使用）。
  static Map<String, double> detectEmotionScores(
    String content, {
    int moodScore = 3,
  }) {
    final assessment = assess(content, moodScore: moodScore);
    return assessment.scores;
  }

  /// 兼容旧接口的整数权重输出。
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
          if (clause.startsWith(t.word, i)) {
            if (!_inNeutralCompound(clause, i, t.word.length)) {
              hit = t;
            }
            break;
          }
        }
        if (hit == null) {
          i++;
          continue;
        }
        final (negated, soft, degree) = _modifiers(
          clause,
          i,
          minStart: lastMatchEnd,
        );
        final w = hit.weight * degree * cw;
        final int v = negated ? (100 - hit.valence) : hit.valence;
        final int a = negated
            ? (45 + ((100 - hit.arousal) - 45) * 0.45).round()
            : hit.arousal;
        vNum += v * w;
        aNum += a * w;
        weightSum += w;

        if (negated) {
          final opp = EmotionCatalog.opposites[hit.key];
          if (opp != null) {
            scores[opp] = (scores[opp] ?? 0) + w * (soft ? 0.8 : 0.55);
          }
          if (cues.length < 6) cues.add('不${hit.word}');
        } else {
          scores[hit.key] = (scores[hit.key] ?? 0) + w;
          if (cues.length < 6 && !cues.contains(hit.word)) cues.add(hit.word);
        }
        i += hit.word.length;
        lastMatchEnd = i;
      }
    }

    final confidence = (weightSum / 3.0).clamp(0.0, 1.0).toDouble();
    final priorV = EmotionCatalog.valenceFromMood(moodScore).toDouble();
    const priorA = 45.0;
    final wText = 0.30 + 0.55 * confidence;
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
      final threshold = max(0.55, top * 0.48);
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
        ? 95
        : ((valence - 50).abs() * 0.35 +
                (arousal - 45).abs() * 0.35 +
                confidence * 18 +
                18)
            .round()
            .clamp(20, 95)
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
      model: 'offline-v3-circumplex',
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
      coping: EmotionCatalog.copingLabel(valence, arousal),
      macroKey: _macroFor(valence, arousal, primaryKey),
    );
  }

  static String _macroFor(int valence, int arousal, String primaryKey) {
    final def = EmotionCatalog.byKey[primaryKey];
    if (def != null && EmotionCatalog.macroByKey.containsKey(def.macro)) {
      return def.macro;
    }
    if (valence < 40 && arousal >= 55) return 'tense';
    if (valence < 40) return 'heavy';
    if (arousal < 35) return 'slow';
    return 'light';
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

  List<String> get topEmotions {
    final sorted = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(3).map((e) => e.key).toList();
  }
}
