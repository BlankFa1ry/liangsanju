import '../domain/entities.dart';
import 'emotion_model.dart';
import 'local_emotion.dart';

/// 本地「读懂自己」引擎（V3.5）——纯确定性计算，零联网、零 AI 依赖。
///
/// 产品与工程边界（V3.5 起固定）：
/// - **事实与规律只由本地引擎产生**：坐标换算、象限白话解释、情绪—场景共现、
///   一分钟小课与月历统计全部可复现、可单测、可解释，不依赖 API Key；
/// - **AI 仅作可选语言润色**：用户显式配置并授权后，AI 只改写单篇共情/建议与
///   周报措辞，且必须锚定本地统计口径，不得编造事件、规律或数字；
/// - 面向用户的文案全部使用日常白话，不出现「效价 / 唤醒 / Plutchik」等术语。
///
/// 理论落点：Russell(1980) 二维模型的白话转译（心里舒不舒服 × 有没有力气）、
/// Gross(1998) 调节策略、情绪粒度（emotional granularity）与行为激活。
class SelfUnderstanding {
  SelfUnderstanding._();

  /// 心里舒不舒服（对应效价 valence，0~100）。
  static String comfortLabel(int valence) {
    if (valence < 38) return '心里不太舒服';
    if (valence < 62) return '说不上舒服不舒服';
    return '心里挺舒服';
  }

  /// 有没有力气 / 身体节奏（对应唤醒 arousal，0~100）。
  static String energyLabel(int arousal) {
    if (arousal < 38) return '没什么力气';
    if (arousal < 62) return '节奏还算平稳';
    return '身体绷得有点紧';
  }

  /// 「身体绷得有点紧 / 节奏偏快」的统一阈值，与 RegulationCatalog.recommend 一致。
  /// V3.6 核查修复：此前 oneLine 用 55、recommend 用 60，导致 55~59 区间
  /// 文案说「先做呼吸」但推荐的是感官着陆，方向不一致。
  static const int highArousal = 60;

  /// 一句话白话解释：把二维坐标翻成「感受 → 所以先做什么」。
  /// 四个象限产出四种不同解释，且方向与 RegulationCatalog.recommend 一致。
  static String oneLine(int valence, int arousal) {
    final comfort = comfortLabel(valence);
    final energy = energyLabel(arousal);
    if (valence < 50 && arousal >= highArousal) {
      return '$comfort、$energy → 先让身体慢下来，再处理事情。';
    }
    if (valence < 50) {
      return '$comfort、$energy → 先补一点休息，不必急着振作。';
    }
    if (arousal >= highArousal) {
      return '$comfort、$energy → 把这份亮色稳稳托住，慢慢品味。';
    }
    return '$comfort、$energy → 就这样待一会儿，不必打扰它。';
  }

  /// 与 oneLine 配套的调节方向短句（不出现术语），与推荐练习一一对应。
  static String nextStep(int valence, int arousal) {
    if (valence < 50 && arousal >= highArousal) return '先做一次呼吸练习';
    if (valence < 50) return '先用五感轻轻回到当下';
    if (arousal >= highArousal) return '用等长呼吸把节奏稳住';
    return '保持现在的节奏就好';
  }

  /// 生活场景词典（正文识别用；标签优先）。
  /// 只收录具体、可复盘的场景词，不收录情绪词本身。
  static const List<String> sceneWords = [
    '加班', '开会', '汇报', '出差', '通勤', '上班', '下班', '排队', '截止',
    '考试', '面试', '项目', '绩效', '客户', '同事', '领导', '老板', '工作',
    '做饭', '吃饭', '外卖', '喝咖啡', '购物', '逛街', '取快递', '收拾房间',
    '睡觉', '熬夜', '失眠', '早起', '午睡', '起床', '洗漱', '洗澡',
    '运动', '跑步', '散步', '健身', '瑜伽', '打球', '爬山', '骑车',
    '家人', '爸妈', '父母', '孩子', '伴侣', '朋友', '聚会', '约会', '吵架',
    '独处', '一个人', '看电影', '听歌', '看书', '刷手机', '旅行', '周末',
    '天气', '下雨', '晴天', '看病', '体检', '医院', '吃药', '结账', '搬家',
  ];

  /// 不属于「生活场景」的情绪词与泛描述词，避免标签污染共现统计
  /// （例如「『疲惫』出现的 3 篇里有 2 篇写到了『疲惫』」这类同义反复）。
  static final Set<String> _nonSceneWords = {
    for (final e in EmotionCatalog.all) e.label,
    for (final m in EmotionCatalog.macros) m.label,
    '情绪', '心情', '感受', '状态', '难受', '不舒服', '累', '紧绷', '低落',
    '沮丧', '压抑', '心累', '崩溃', '开心', '难过', '焦虑', '平静', '放松',
    '压力', '烦躁', '委屈', '生气', '害怕', '孤独', '内疚', '失落', '麻木',
    '想念', '期待', '满足', '感恩', '释然', '自豪', '意外', '踏实', '松弛',
    '安全', '疲惫',
  };

  /// 从单篇日记提取场景词（标签优先，正文按出现位置补齐，去重，最多 4 个）。
  static List<String> scenesOf(Diary diary) {
    final scenes = <String>{};
    for (final raw in diary.tags) {
      if (scenes.length >= 4) break;
      final t = raw.trim().replaceAll('#', '');
      if (t.length >= 2 && t.length <= 8 && !_nonSceneWords.contains(t)) {
        scenes.add(t);
      }
    }
    final positions = <String, int>{};
    for (final word in sceneWords) {
      final idx = diary.content.indexOf(word);
      if (idx >= 0 && !_nonSceneWords.contains(word)) positions[word] = idx;
    }
    final byOrder = positions.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    for (final entry in byOrder) {
      if (scenes.length >= 4) break;
      scenes.add(entry.key);
    }
    return scenes.toList()..sort();
  }

  /// 从单篇日记提取用于共现的情绪 key（优先用户所选，空时本地引擎推断）。
  static List<String> emotionsOf(Diary diary) {
    if (diary.emotions.isNotEmpty) {
      return diary.emotions.where(EmotionCatalog.byKey.containsKey).toSet().toList();
    }
    final local = LocalEmotion.assess(
      diary.content,
      moodScore: diary.moodScore,
    );
    return local.analysis.emotions
        .where(EmotionCatalog.byKey.containsKey)
        .take(2)
        .toList();
  }

  /// 情绪—场景共现复盘：只报「至少 2 篇且占该场景一半以上」的规律，
  /// 样本不足时返回空列表，绝不硬编规律。
  static List<CoOccurrence> coOccurrences(
    List<Diary> diaries, {
    int limit = 3,
    int minCount = 2,
  }) {
    final sceneDocs = <String, int>{};
    final pairDocs = <String, int>{};

    for (final diary in diaries) {
      final scenes = scenesOf(diary);
      if (scenes.isEmpty) continue;
      final emotions = emotionsOf(diary);
      if (emotions.isEmpty) continue;
      for (final scene in scenes) {
        sceneDocs[scene] = (sceneDocs[scene] ?? 0) + 1;
        for (final emotion in emotions) {
          final key = '$scene|$emotion';
          pairDocs[key] = (pairDocs[key] ?? 0) + 1;
        }
      }
    }

    final sorted = <CoOccurrence>[];
    for (final entry in pairDocs.entries) {
      final parts = entry.key.split('|');
      final scene = parts[0];
      final emotion = parts[1];
      // 场景与情绪同名（如标签「疲惫」+ 情绪 fatigue）不是发现，跳过。
      if (scene == EmotionCatalog.labelOf(emotion)) continue;
      final total = sceneDocs[scene] ?? 0;
      final count = entry.value;
      if (count < minCount || total < minCount || count * 2 < total) continue;
      sorted.add(
        CoOccurrence(
          scene: scene,
          emotion: emotion,
          count: count,
          sceneTotal: total,
          ratio: count / total,
        ),
      );
    }
    sorted.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      final byRatio = b.ratio.compareTo(a.ratio);
      if (byRatio != 0) return byRatio;
      return a.scene.compareTo(b.scene);
    });
    // 同一场景最多保留一条最强搭配，避免一个「加班」刷屏、也避免过度解读。
    final result = <CoOccurrence>[];
    final seenScenes = <String>{};
    for (final item in sorted) {
      if (!seenScenes.add(item.scene)) continue;
      result.add(item);
      if (result.length >= limit) break;
    }
    return result;
  }

  /// 一分钟情绪小课：4 张卡片，尽量用用户自己的真实日记举例。
  static List<LessonCard> lessons(List<Diary> diaries) {
    final sample = _pickExample(diaries);
    final seenEmotions = <String>{
      for (final d in diaries) ...emotionsOf(d),
    };
    final names = seenEmotions.take(3).map(EmotionCatalog.labelOf).toList();
    final emotionLine = names.isEmpty
        ? '比如「疲惫」「焦虑」「平静」，都是情绪的名字。'
        : '你已经写下过「${names.join('」「')}」，这些都是在给自己做情绪命名。';

    return [
      LessonCard(
        title: '情绪不只分「好」和「不好」',
        body: '同样是不舒服，有时只是累得没力气，有时却是心里发紧、坐立不安。'
            '把它们分开，照顾的方式才会对得上。',
        example: sample == null
            ? '可以把情绪想成两个问题：心里舒不舒服？身体有没有力气？'
            : '你写过：「${sample.$1}」\n当时是「${sample.$2}」，'
                '${oneLine(sample.$3, sample.$4)}',
        footnote: '背后：Russell 情绪二维模型（白话版）',
      ),
      LessonCard(
        title: '四种状态，四种照顾方式',
        body: '心里不太舒服又绷得紧 → 先让身体慢下来；'
            '不舒服又没力气 → 先补休息，不催自己振作；'
            '亮着但节奏快 → 稳稳托住；安稳松弛 → 就这样待着。',
        example: '不需要记住名字，只要问自己：现在更需要「慢下来」，还是「补一点」？',
        footnote: '背后：Gross 情绪调节过程模型',
      ),
      LessonCard(
        title: '给情绪起个名字，它就会轻一点',
        body: '把「我状态不好」说成「我有点疲惫，还带点委屈」，'
            '模糊的难受就会变成能看清楚、能照顾的具体感受。',
        example: emotionLine,
        footnote: '背后：情绪粒度（emotional granularity）',
      ),
      LessonCard(
        title: '记录不是考试，断续也没关系',
        body: '心光不会给漏记的日子扣分，也不会拿你和别人比。'
            '想写就写一句，不想写就歇着；每一次回看，都是在慢慢认识自己。',
        example: '从「看见」到「读懂」，再到「会照顾自己」，本来就是慢慢来的事。',
        footnote: '初心：简单、温和、不制造新焦虑',
      ),
    ];
  }

  /// 挑一条坐标信息完整、长度适中的真实日记作为小课例子。
  static (String, String, int, int)? _pickExample(List<Diary> diaries) {
    for (final d in diaries) {
      if (d.valence == null || d.arousal == null) continue;
      if (d.content.trim().length < 6 || d.content.trim().length > 90) continue;
      final snippet = d.content.trim().replaceAll(RegExp(r'\s+'), ' ');
      final inferred = LocalEmotion.assess(d.content, moodScore: d.moodScore)
          .analysis
          .emotions;
      final rawKey = d.emotions.isNotEmpty
          ? d.emotions.first
          : (inferred.isEmpty ? null : inferred.first);
      final emotionKey = EmotionCatalog.byKey.containsKey(rawKey ?? '')
          ? rawKey!
          : EmotionCatalog.fallbackKey(d.moodScore);
      return (snippet, EmotionCatalog.labelOf(emotionKey), d.valence!, d.arousal!);
    }
    return null;
  }
}

/// 一条「场景 → 情绪」共现发现（含精确次数，防止过度解读）。
class CoOccurrence {
  final String scene;
  final String emotion;
  final int count;
  final int sceneTotal;
  final double ratio;

  const CoOccurrence({
    required this.scene,
    required this.emotion,
    required this.count,
    required this.sceneTotal,
    required this.ratio,
  });

  String get sentence =>
      '「$scene」出现的 $sceneTotal 篇里，有 $count 篇写到了「${EmotionCatalog.labelOf(emotion)}」';
}

/// 一分钟情绪小课的一页。
class LessonCard {
  final String title;
  final String body;
  final String example;
  final String footnote;

  const LessonCard({
    required this.title,
    required this.body,
    required this.example,
    required this.footnote,
  });
}
