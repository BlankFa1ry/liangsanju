import '../domain/entities.dart';
import 'emotion_model.dart';

/// 本地离线情绪引擎（V2 重写）：
/// 以用户自评 moodScore 为效价锚点，结合 Plutchik 8 类 + 日常复合状态词典识别具体情绪，
/// 按 Russell 二维模型输出 valence / arousal，并按情绪类别匹配差异化共情与建议。
class LocalEmotion {
  LocalEmotion._();

  /// 每类情绪的中文口语词典（去重后按命中次数计分）。
  static const Map<String, List<String>> lexicon = {
    'joy': [
      '开心', '高兴', '快乐', '幸福', '欢喜', '雀跃', '太好了', '真棒', '满足',
      '笑', '美滋滋', '爽', '愉悦', '兴奋', '惊喜',
    ],
    'trust': [
      '安心', '踏实', '放心', '相信', '可靠', '温暖', '被接住', '信赖', '稳',
      '有依靠', '被理解', '被支持',
    ],
    'anticipation': [
      '期待', '盼', '打算', '计划', '准备', '马上', '就要', '想做', '预约',
      '下一步', '未来', '希望',
    ],
    'surprise': [
      '没想到', '居然', '竟然', '突然', '意外', '惊讶', '惊了', '猝不及防',
      '出乎意料', '吓一跳',
    ],
    'sadness': [
      '难过', '悲伤', '伤心', '低落', '失落', '哭', '眼泪', '心酸', '沮丧',
      '沉', '闷', '难受', '遗憾', '想哭',
    ],
    'disgust': [
      '讨厌', '恶心', '反感', '腻', '排斥', '糟心', '受不了', '不想碰',
      '看不惯', '别扭', '不舒服',
    ],
    'anger': [
      '生气', '愤怒', '气死', '恼火', '火大', '发火', '暴躁', '凭什么',
      '不可理喻', '气人', '烦躁', '想发火',
    ],
    'fear': [
      '害怕', '恐惧', '慌', '紧张', '怕', '心慌', '惊恐', '忐忑', '不安',
      '毛骨悚然', '不敢',
    ],
    'calm': [
      '平静', '安静', '松弛', '放松', '舒缓', '宁静', '自在', '平稳', '慢慢',
      '不急', '从容',
    ],
    'fatigue': [
      '累', '疲惫', '困', '没力气', '乏力', '熬', '精疲力尽', '倦怠',
      '撑不住', '心累', '乏', '打不起精神',
    ],
    'anxiety': [
      '焦虑', '压力', '紧绷', '睡不着', '失眠', '心烦', '坐立不安', '纠结',
      '内耗', '着急', '忙不过来', '担心', '怕来不及',
    ],
    'wronged': [
      '委屈', '被误解', '冤', '不公', '憋屈', '不被理解', '误解', '凭什么',
      '不公平', '被冤枉',
    ],
    'relief': [
      '释然', '松了口气', '终于', '放下', '没事了', '轻松了', '过去了',
      '踏实了', '解开了', '化了',
    ],
    'gratitude': [
      '感谢', '谢谢', '感恩', '被照顾', '被帮', '幸运', '珍惜', '感动',
      '有人惦记', '暖心',
    ],
    'lonely': [
      '孤独', '孤单', '一个人', '没人', '空落落', '寂寞', '想有人陪',
      '没人说话', '孤零零',
    ],
    'guilt': [
      '内疚', '愧疚', '对不起', '自责', '后悔', '抱歉', '没做好', '亏欠',
      '不该', '怪自己',
    ],
  };

  /// 危机信号关键词：命中后一律标记 risk_flag = 1。
  static const List<String> crisisKeywords = [
    '不想活', '活不下去', '自杀', '轻生', '自伤', '伤害自己', '结束生命',
    '没有意义', '活着没意思', '想死', '了结', '割腕', '跳楼',
  ];

  static bool hasCrisisSignal(String text) {
    final lower = text.toLowerCase();
    return crisisKeywords.any(lower.contains);
  }

  /// 识别文本命中的情绪类别及权重（按命中词数降序）。
  static Map<String, int> detectEmotions(String content) {
    final scores = <String, int>{};
    lexicon.forEach((key, words) {
      var hits = 0;
      for (final word in words) {
        if (word.trim().isEmpty) continue;
        if (content.contains(word)) hits++;
      }
      if (hits > 0) scores[key] = hits;
    });
    final sorted = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in sorted) e.key: e.value};
  }

  static AiAnalysis estimate(
    String content,
    String diaryId, {
    int moodScore = 3,
    List<String>? selectedEmotions,
  }) {
    final crisis = hasCrisisSignal(content);
    final detected = detectEmotions(content);
    final chosen = <String>[
      ...?selectedEmotions?.where(EmotionCatalog.byKey.containsKey),
    ];

    // 主情绪优先级：用户主动选择 > 文本命中最高分 > 自评分兜底。
    String primaryKey;
    if (chosen.isNotEmpty) {
      primaryKey = chosen.first;
    } else if (detected.isNotEmpty) {
      primaryKey = detected.keys.first;
    } else {
      primaryKey = EmotionCatalog.fallbackKey(moodScore);
    }

    // 综合标签：用户选择 + 文本命中的前 2 个，最多 3 个。
    final combined = <String>[...chosen];
    for (final key in detected.keys) {
      if (combined.length >= 3) break;
      if (!combined.contains(key)) combined.add(key);
    }
    if (combined.isEmpty) combined.add(primaryKey);

    // Russell 二维坐标：自评锚定 Valence，情绪标签校正 Valence 与 Arousal。
    final anchor = EmotionCatalog.valenceFromMood(moodScore);
    final emotionValence = _avg(combined.map((k) => EmotionCatalog.byKey[k]!.valence));
    final emotionArousal = _avg(combined.map((k) => EmotionCatalog.byKey[k]!.arousal));
    var valence = (anchor * 0.6 + emotionValence * 0.4).round();
    var arousal = emotionArousal;
    if (chosen.isEmpty && detected.isEmpty) {
      arousal = 45;
    }
    if (RegExp(r'激动|紧张|崩溃|心跳|慌|急|惊').hasMatch(content)) {
      arousal = _clamp(arousal + 10, 5, 98);
    }
    if (RegExp(r'平静|放松|慢慢|安静|困|松弛|舒缓').hasMatch(content)) {
      arousal = _clamp(arousal - 10, 5, 98);
    }

    final intensity = crisis
        ? 95
        : _clamp(
            ((valence - 50).abs() + (arousal - 50).abs()) ~/ 2 + 22,
            20,
            95,
          );

    final String empathy;
    final String suggestion;
    if (crisis) {
      empathy = '读到这些，我很在意你此刻的感受，你不必一个人扛着。';
      suggestion =
          '请先联系身边信任的人，或拨打心理援助热线寻求及时支持，你值得被好好照顾。';
      primaryKey = 'need_support';
      valence = 8;
      arousal = 85;
    } else {
      final script = EmotionCatalog.scriptFor(primaryKey, '$content|$diaryId');
      empathy = script[0];
      suggestion = script[1];
    }

    return AiAnalysis(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      diaryId: diaryId,
      source: 'local',
      provider: 'local-rules',
      model: 'offline-v2-plutchik',
      emotionLabel: EmotionCatalog.labelOf(primaryKey),
      emotions: crisis ? const ['need_support'] : combined,
      valence: valence,
      arousal: arousal,
      intensity: intensity,
      empathyText: empathy,
      suggestionText: suggestion,
      riskFlag: crisis ? 1 : 0,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static int _avg(Iterable<int> values) {
    final list = values.toList();
    if (list.isEmpty) return 50;
    return (list.reduce((a, b) => a + b) / list.length).round();
  }

  static int _clamp(int v, int lo, int hi) =>
      v < lo ? lo : (v > hi ? hi : v);
}
