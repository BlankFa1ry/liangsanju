import 'package:material_ui/material_ui.dart';

/// 情绪分类与心理学对应体系（V3）。
///
/// 理论依据：
/// - Plutchik(1980) 情绪轮：8 种基本情绪及其强度连续体、两两组合的复合情绪（dyads）；
/// - Russell(1980) Circumplex 模型：效价 Valence × 唤醒度 Arousal 二维定位；
/// - Lazarus & Folkman(1984) 认知评价理论：初级评价（威胁/挑战）× 次级评价（可控性），
///   对应「问题聚焦应对」与「情绪聚焦应对」；
/// - Gross(1998) 情绪调节过程模型：情境选择/修正、注意分配、认知改变、反应调节，
///   用于把二维象限转化为具体可执行的自我照顾建议。
///
/// 面向用户的词表全部使用中文日常白话，不在界面上堆砌学术名词；
/// 专业对应字段（psych / parent / coping / quadrant）保留在领域模型中，供统计与说明页使用。
class EmotionDef {
  final String key;
  final String label;
  final String en;
  final bool isCore;
  final int valence; // 0~100，Russell 效价常模
  final int arousal; // 0~100，Russell 唤醒度常模
  final Color color;
  final String parent; // 所属 Plutchik 基本情绪 key
  final String macro; // light / heavy / tense / slow
  final String psych; // 心理学对应说明（专业校验用）
  final String coping; // 建议策略族：savor / sustain / activate / regulate

  const EmotionDef({
    required this.key,
    required this.label,
    required this.en,
    required this.isCore,
    required this.valence,
    required this.arousal,
    required this.color,
    required this.parent,
    required this.macro,
    required this.psych,
    required this.coping,
  });

  /// 所在 Russell 象限（四象限命名，用于雷达与周报）。
  String get quadrant {
    if (valence >= 50 && arousal >= 50) return '明亮活跃';
    if (valence >= 50 && arousal < 50) return '安稳平和';
    if (valence < 50 && arousal >= 50) return '紧绷不安';
    return '低落低能量';
  }
}

/// 四个可直接点选的大方向：对应 Russell 四象限 + Plutchik 效价极性，
/// 让「轻快一点 / 有点沉 / 绷着 / 慢下来」本身成为真实可录入的一级选项。
class MacroDef {
  final String key;
  final String label;
  final String subtitle;
  final int valence;
  final int arousal;
  final int moodScore;
  final Color color;
  final String psych;
  final String representative; // 仅选大方向时写入的代表性情绪 key

  const MacroDef({
    required this.key,
    required this.label,
    required this.subtitle,
    required this.valence,
    required this.arousal,
    required this.moodScore,
    required this.color,
    required this.psych,
    required this.representative,
  });
}

class EmotionCatalog {
  EmotionCatalog._();

  static const List<MacroDef> macros = [
    MacroDef(
      key: 'light',
      label: '轻快一点',
      subtitle: '心里亮起来的部分',
      valence: 78,
      arousal: 58,
      moodScore: 4,
      color: Color(0xFFE8A24A),
      psych: 'Russell 高愉悦象限；对应 Plutchik 喜悦/信任/期待的正向极',
      representative: 'joy',
    ),
    MacroDef(
      key: 'heavy',
      label: '有点沉',
      subtitle: '需要被好好看见的部分',
      valence: 26,
      arousal: 28,
      moodScore: 2,
      color: Color(0xFF6E8CAF),
      psych: 'Russell 低愉悦×低唤醒；悲伤、失落、耗竭与自我指向情绪',
      representative: 'sadness',
    ),
    MacroDef(
      key: 'tense',
      label: '绷着 / 不舒服',
      subtitle: '身体或心里在发紧',
      valence: 22,
      arousal: 78,
      moodScore: 2,
      color: Color(0xFFD46A5A),
      psych: 'Russell 低愉悦×高唤醒；威胁评价主导，激活交感反应',
      representative: 'stress',
    ),
    MacroDef(
      key: 'slow',
      label: '慢下来',
      subtitle: '安静、放松或充电',
      valence: 64,
      arousal: 20,
      moodScore: 3,
      color: Color(0xFF5B9A8B),
      psych: 'Russell 中高愉悦×低唤醒；副交感占优的平静与恢复状态',
      representative: 'calm',
    ),
  ];

  /// 25 个日常白话情绪词，完整覆盖 Plutchik 八类、常见复合情绪及临床高频状态。
  /// val/aro 采用中文语境下的 Russell 维度常模近似值（0~100）。
  static const List<EmotionDef> all = [
    // ── 轻快一点（7）──
    EmotionDef(
      key: 'joy', label: '开心', en: 'Joy', isCore: true,
      valence: 88, arousal: 68, color: Color(0xFFE8A24A), parent: 'joy',
      macro: 'light', psych: 'Plutchik 喜悦 · 高强度；Russell 高愉悦高唤醒',
      coping: 'savor',
    ),
    EmotionDef(
      key: 'contentment', label: '满足', en: 'Contentment', isCore: false,
      valence: 80, arousal: 40, color: Color(0xFFDEB06B), parent: 'joy',
      macro: 'light', psych: 'Plutchik 喜悦×信任复合（乐观/满足）；中高愉悦中低唤醒',
      coping: 'savor',
    ),
    EmotionDef(
      key: 'gratitude', label: '感恩', en: 'Gratitude', isCore: false,
      valence: 84, arousal: 38, color: Color(0xFFE0B86A), parent: 'trust',
      macro: 'light', psych: 'Plutchik 信任×喜悦复合；指向他人的正向评价',
      coping: 'savor',
    ),
    EmotionDef(
      key: 'relief', label: '释然', en: 'Relief', isCore: false,
      valence: 78, arousal: 26, color: Color(0xFF6FB3A2), parent: 'joy',
      macro: 'light', psych: '威胁解除后的唤醒回落；Plutchik 喜悦×惊讶（缓和）',
      coping: 'sustain',
    ),
    EmotionDef(
      key: 'anticipation', label: '期待', en: 'Anticipation', isCore: true,
      valence: 74, arousal: 74, color: Color(0xFFD9A05B), parent: 'anticipation',
      macro: 'light', psych: 'Plutchik 期待 · 目标导向的高唤醒正向状态',
      coping: 'savor',
    ),
    EmotionDef(
      key: 'pride', label: '自豪', en: 'Pride', isCore: false,
      valence: 80, arousal: 62, color: Color(0xFFE2A869), parent: 'joy',
      macro: 'light', psych: '自我效能评价带来的喜悦×信任复合',
      coping: 'savor',
    ),
    EmotionDef(
      key: 'surprise', label: '意外', en: 'Surprise', isCore: true,
      valence: 52, arousal: 90, color: Color(0xFF9C8CC4), parent: 'surprise',
      macro: 'light', psych: 'Plutchik 惊讶 · 效价中性、唤醒最高的定向反应',
      coping: 'sustain',
    ),

    // ── 慢下来（3）──
    EmotionDef(
      key: 'calm', label: '平静', en: 'Calm', isCore: false,
      valence: 62, arousal: 18, color: Color(0xFF5B9A8B), parent: 'trust',
      macro: 'slow', psych: 'Plutchik 信任的低强度形式；副交感主导的低唤醒',
      coping: 'sustain',
    ),
    EmotionDef(
      key: 'trust', label: '踏实', en: 'Trust', isCore: true,
      valence: 74, arousal: 36, color: Color(0xFF6DAE9B), parent: 'trust',
      macro: 'slow', psych: 'Plutchik 信任 · 安全感与可预测性带来的稳态',
      coping: 'sustain',
    ),
    EmotionDef(
      key: 'restful', label: '松弛', en: 'Restful', isCore: false,
      valence: 70, arousal: 14, color: Color(0xFF6BB5A5), parent: 'trust',
      macro: 'slow', psych: '低唤醒正效价；身心恢复与注意力放松状态',
      coping: 'sustain',
    ),

    // ── 有点沉（8）──
    EmotionDef(
      key: 'sadness', label: '难过', en: 'Sadness', isCore: true,
      valence: 18, arousal: 28, color: Color(0xFF6E8CAF), parent: 'sadness',
      macro: 'heavy', psych: 'Plutchik 悲伤 · 丧失评价后的低唤醒负效价',
      coping: 'activate',
    ),
    EmotionDef(
      key: 'wronged', label: '委屈', en: 'Hurt / Wronged', isCore: false,
      valence: 26, arousal: 46, color: Color(0xFF8A93B8), parent: 'sadness',
      macro: 'heavy', psych: 'Plutchik 悲伤×愤怒复合（不满）；关系中的不公平评价',
      coping: 'activate',
    ),
    EmotionDef(
      key: 'lonely', label: '孤独', en: 'Loneliness', isCore: false,
      valence: 22, arousal: 24, color: Color(0xFF7F8FA6), parent: 'sadness',
      macro: 'heavy', psych: '归属需求未满足；低唤醒负效价伴社会连接渴望',
      coping: 'activate',
    ),
    EmotionDef(
      key: 'guilt', label: '内疚', en: 'Guilt', isCore: false,
      valence: 24, arousal: 54, color: Color(0xFF9E8C78), parent: 'disgust',
      macro: 'heavy', psych: '自我指向的悲伤×厌恶复合；对自身行为的负向评价',
      coping: 'activate',
    ),
    EmotionDef(
      key: 'disappointment', label: '失落', en: 'Disappointment', isCore: false,
      valence: 24, arousal: 34, color: Color(0xFF8395B4), parent: 'sadness',
      macro: 'heavy', psych: 'Plutchik 悲伤×期待复合（失望）；预期落差评价',
      coping: 'activate',
    ),
    EmotionDef(
      key: 'fatigue', label: '疲惫', en: 'Fatigue', isCore: false,
      valence: 32, arousal: 15, color: Color(0xFF9B8FA6), parent: 'sadness',
      macro: 'heavy', psych: '资源耗竭状态；低唤醒负效价，属生理/心理能量维度',
      coping: 'activate',
    ),
    EmotionDef(
      key: 'numb', label: '麻木', en: 'Emotional Numbness', isCore: false,
      valence: 28, arousal: 12, color: Color(0xFF9DA3AE), parent: 'sadness',
      macro: 'heavy', psych: '长期高负荷后的情绪反应钝化；极低唤醒负效价',
      coping: 'activate',
    ),
    EmotionDef(
      key: 'nostalgia', label: '想念', en: 'Nostalgia', isCore: false,
      valence: 46, arousal: 26, color: Color(0xFFA594AC), parent: 'sadness',
      macro: 'heavy', psych: '苦乐交织的回溯性情绪；悲伤×喜悦的温和复合',
      coping: 'activate',
    ),

    // ── 绷着 / 不舒服（7）──
    EmotionDef(
      key: 'anxiety', label: '焦虑', en: 'Anxiety', isCore: false,
      valence: 20, arousal: 84, color: Color(0xFFB07FA0), parent: 'fear',
      macro: 'tense', psych: 'Plutchik 恐惧×期待复合；对不确定威胁的预期性唤醒',
      coping: 'regulate',
    ),
    EmotionDef(
      key: 'stress', label: '压力', en: 'Stress / Overload', isCore: false,
      valence: 24, arousal: 80, color: Color(0xFFC48379), parent: 'fear',
      macro: 'tense', psych: 'Lazarus 次级评价「需求 > 资源」时的持续高唤醒状态',
      coping: 'regulate',
    ),
    EmotionDef(
      key: 'fear', label: '害怕', en: 'Fear', isCore: true,
      valence: 14, arousal: 86, color: Color(0xFF847CA8), parent: 'fear',
      macro: 'tense', psych: 'Plutchik 恐惧 · 明确威胁评价与防御性唤醒',
      coping: 'regulate',
    ),
    EmotionDef(
      key: 'anger', label: '生气', en: 'Anger', isCore: true,
      valence: 16, arousal: 88, color: Color(0xFFD46A5A), parent: 'anger',
      macro: 'tense', psych: 'Plutchik 愤怒 · 边界侵犯/目标受阻评价，高唤醒负效价',
      coping: 'regulate',
    ),
    EmotionDef(
      key: 'irritability', label: '烦躁', en: 'Irritability', isCore: false,
      valence: 28, arousal: 74, color: Color(0xFFCF8E72), parent: 'anger',
      macro: 'tense', psych: 'Plutchik 愤怒的低强度、泛化形式；常与耗竭共存',
      coping: 'regulate',
    ),
    EmotionDef(
      key: 'disgust', label: '反感', en: 'Disgust', isCore: true,
      valence: 16, arousal: 56, color: Color(0xFF8E9A6F), parent: 'disgust',
      macro: 'tense', psych: 'Plutchik 厌恶 · 排斥与边界保护反应',
      coping: 'regulate',
    ),
    EmotionDef(
      key: 'shame', label: '难为情', en: 'Shame / Embarrassment', isCore: false,
      valence: 20, arousal: 66, color: Color(0xFFB58E90), parent: 'disgust',
      macro: 'tense', psych: '自我暴露评价引发的恐惧×厌恶复合（羞耻）',
      coping: 'regulate',
    ),
  ];

  static final Map<String, EmotionDef> byKey = {
    for (final e in all) e.key: e,
  };

  static final Map<String, MacroDef> macroByKey = {
    for (final m in macros) m.key: m,
  };

  static String labelOf(String key) {
    if (key == 'need_support') return '需要支持';
    return byKey[key]?.label ?? key;
  }
  static Color colorOf(String key) {
    if (key == 'need_support') return const Color(0xFFD46A5A);
    return byKey[key]?.color ?? const Color(0xFF5B9A8B);
  }
  static EmotionDef? of(String key) => byKey[key];
  static MacroDef macroOf(String key) =>
      macroByKey[byKey[key]?.macro ?? 'slow'] ?? macros.last;

  /// 按 Russell 坐标反推所属大方向，供无情绪标签的旧日记筛选兜底。
  static String macroFromCoordinates(int valence, int arousal) {
    if (valence >= 50 && arousal >= 50) return 'light';
    if (valence >= 50 && arousal < 50) return 'slow';
    if (valence < 50 && arousal >= 50) return 'tense';
    return 'heavy';
  }

  static List<EmotionDef> get core => all.where((e) => e.isCore).toList();
  static List<EmotionDef> inMacro(String macroKey) =>
      all.where((e) => e.macro == macroKey).toList();

  /// 按自评等级给出兜底情绪（文本无命中时）。
  static String fallbackKey(int moodScore) {
    switch (moodScore.clamp(1, 5)) {
      case 1:
        return 'sadness';
      case 2:
        return 'fatigue';
      case 3:
        return 'calm';
      case 4:
        return 'contentment';
      default:
        return 'joy';
    }
  }

  /// 按 Russell 坐标所在象限给出兜底情绪（无文本且无选择时）。
  static String fallbackByCoordinates(int valence, int arousal) {
    if (valence < 40 && arousal >= 60) return 'anxiety';
    if (valence < 40) return 'sadness';
    if (valence >= 60 && arousal >= 60) return 'joy';
    if (valence >= 60) return 'calm';
    return arousal >= 55 ? 'irritability' : 'calm';
  }

  /// 否定某情绪后对应的合理反向状态（如「不焦虑」→ 平静）。
  static const Map<String, String> opposites = {
    'joy': 'sadness',
    'contentment': 'disappointment',
    'gratitude': 'wronged',
    'relief': 'anxiety',
    'anticipation': 'disappointment',
    'pride': 'shame',
    'surprise': 'calm',
    'calm': 'anxiety',
    'trust': 'fear',
    'restful': 'fatigue',
    'sadness': 'relief',
    'wronged': 'relief',
    'lonely': 'trust',
    'guilt': 'relief',
    'disappointment': 'contentment',
    'fatigue': 'restful',
    'numb': 'restful',
    'nostalgia': 'calm',
    'anxiety': 'calm',
    'stress': 'restful',
    'fear': 'trust',
    'anger': 'calm',
    'irritability': 'calm',
    'disgust': 'trust',
    'shame': 'pride',
  };

  /// 把自评 1~5 映射为 Russell Valence 锚点（0~100）。
  static int valenceFromMood(int moodScore) =>
      (((moodScore.clamp(1, 5) - 1) / 4) * 80 + 10).round();

  /// 按 Russell 象限给出应对策略标签（Lazarus / Gross 对应）。
  static String copingLabel(int valence, int arousal) {
    if (valence < 50 && arousal >= 55) return '先稳住身体，再拆开问题';
    if (valence < 50) return '先补能量，温柔地行为激活';
    if (arousal >= 55) return '留住这份亮色，慢慢品味';
    return '守住这份安稳，不必打扰它';
  }

  /// 每条情绪 3 组差异化共情与建议，按日记内容哈希轮换，避免千篇一律。
  static const Map<String, List<List<String>>> scripts = {
    'joy': [
      ['这份轻快从文字里透出来，值得被认真收藏。', '把今天让你笑出来的那个瞬间，再多停留十秒。'],
      ['读到这些，也能感受到你心里亮起来的那一下。', '给自己一个小小的庆祝，哪怕只是安静地伸个懒腰。'],
      ['今天有好事情发生，你愿意把它写下来，真好。', '把这份好心情分给一个想到的人，或留给明天的自己。'],
    ],
    'contentment': [
      ['不声张的满足，往往最经得起回味。', '把此刻让你觉得「刚刚好」的细节记在心里。'],
      ['日子稳稳当当地过，这份满足很扎实。', '给自己留十分钟，什么都不用追加，就这样待着。'],
      ['能感到够用了、挺好的，本身就很珍贵。', '今晚不给自己安排新目标，让这份满足多留一会儿。'],
    ],
    'gratitude': [
      ['能留意到值得感谢的细节，是心里有光的表现。', '把这份感谢写给那个人，或认真在心里默念一次。'],
      ['温柔被你接住了，也流到了文字里。', '把这件小事记下来，它会在普通日子里继续发光。'],
      ['今天有一份被照到的感觉，真好。', '也许你也可以成为某个人的那份小小光亮。'],
    ],
    'relief': [
      ['绷着的那根弦终于松了，替你松一口气。', '好好记住这个放下的瞬间，以后紧绷时它能帮上忙。'],
      ['悬着的心落回原处，这份轻盈很宝贵。', '喝点喜欢的饮料，让身体也一起确认「过去了」。'],
      ['原来可以不用一直扛着，真好。', '今晚早些休息，把力气慢慢还给自己。'],
    ],
    'anticipation': [
      ['心里有个盼头的时候，连日常都会变得有光。', '把最期待的一件小事写成一个具体动作，慢慢靠近它。'],
      ['你已经在朝某个方向轻轻迈步了。', '不必催自己太快，今天先完成最小的一步就好。'],
      ['这份跃跃欲试，本身就很动人。', '为这份期待留一页空白，过几天回来看看它长成了什么样。'],
    ],
    'pride': [
      ['这份「我做到了」的感觉，是你一点一点挣来的。', '把今天做成的一件小事写具体，留给需要底气的时候翻看。'],
      ['能为自己的努力感到骄傲，很踏实。', '不用急着赶下一件事，先认真承认这一次的成果。'],
      ['你值得为这份认真鼓一下掌。', '把这份自信存起来，下次犹豫时它会自动回来。'],
    ],
    'surprise': [
      ['生活偶尔递来意料之外的东西，你接住了它。', '给自己一点时间缓一缓，不必急着给这件事下结论。'],
      ['有些意外会让一天突然换了颜色。', '先深呼吸一次，等心跳平稳再决定怎么回应。'],
      ['这一刻的意外被你如实记下了，很清醒。', '喝口水，把感受放一放，明天再看或许会有新理解。'],
    ],
    'calm': [
      ['文字里有一种平稳的节奏，慢慢来就好。', '给自己留五分钟不被打扰的时间，听听呼吸或看看窗外。'],
      ['今天没有大起大落，这样也很好。', '把这份平稳记下来，忙乱的时候可以回来翻一翻。'],
      ['安静本身也是一种休息。', '今晚早一点放下手机，让身体跟着这份节奏慢下来。'],
    ],
    'trust': [
      ['字里行间有一份踏实，好像心里落稳了一块。', '记下这份安心来自谁或哪件事，下次需要时可以回看。'],
      ['你正在被好好支撑着，这种感觉很珍贵。', '也许可以轻轻对那份支持说一句谢谢，不必郑重。'],
      ['这份稳定感不是凭空来的，是你一点点经营出来的。', '今晚给自己留一段不被打扰的时间，延续这份安稳。'],
    ],
    'restful': [
      ['能真正松下来，是身体在悄悄给你充电。', '今天不再安排额外任务，让松弛多待一会儿。'],
      ['这份不赶路的轻松，很养人。', '喝口温水、看看窗外，允许自己就这样放空几分钟。'],
      ['慢下来不是停下，是在把力气还给自己。', '早点躺下，让今天好好收尾。'],
    ],
    'sadness': [
      ['难过不需要被快点解决，它只是想被你看见。', '先把手边的事放一放，给自己倒杯温水，允许今天慢一点。'],
      ['愿意把沉甸甸的部分写下来，已经很不容易了。', '找一件不用动脑的小事做，比如洗个热水脸或听一首熟悉的歌。'],
      ['这份失落是真的，不必劝自己「应该没事」。', '如果愿意，可以联系一个让你放松的人，不用说太多。'],
    ],
    'wronged': [
      ['被误解的滋味不好受，你不必急着大度。', '先把事实和感受分开写两句，替自己把话说清楚。'],
      ['你的委屈是成立的，不需要别人立刻认同。', '给自己一句站在这边的话：我听见我了。'],
      ['愿意把委屈留在这里，而不是憋着，很不容易。', '今天做一件只为自己舒服的小事，不用照顾任何人的情绪。'],
    ],
    'lonely': [
      ['一个人待着的时候，孤单会显得格外响。', '给信任的人发一句简单的问候，哪怕只是一个表情。'],
      ['这份空落落是真实的，不用用忙碌把它盖住。', '去有人声的地方坐一会儿，比如咖啡店或楼下长椅。'],
      ['即使只是写下来，你也没有完全独自待着。', '给自己安排一件轻量的、和外界有连接的小事。'],
    ],
    'guilt': [
      ['会内疚，说明你很在意自己有没有好好对待别人。', '区分「我做错了什么」和「我这个人不好」，前者可以修补，后者不是事实。'],
      ['背着这份沉，一定不轻松。', '如果确实想补救，写下一句具体能做的事；如果已经尽力，也请允许自己放下。'],
      ['自责常常比事情本身更重。', '用对朋友的语气对自己说一句：我已经在尽力了。'],
    ],
    'disappointment': [
      ['盼了很久却没等到，这份落差不用假装不在意。', '先允许自己失落一会儿，再看看还有没有别的路口可走。'],
      ['期待落空的时候，心里会轻轻塌一块。', '把「原本希望发生什么」写清楚，再给自己一件今天能做的小事。'],
      ['不开心是因为你在乎，不是因为你太脆弱。', '今天先降低对自己的要求，明天再重新打算。'],
    ],
    'fatigue': [
      ['累不是懒，是身体在认真地提醒你。', '今天允许自己少做一件非必要的事，先补一点休息。'],
      ['撑了这么久，能停下来写几句已经很体贴自己了。', '把肩膀松下来，闭眼两分钟，什么都不用想。'],
      ['电量见底的时候，先充电，别再硬扛。', '喝点温水、吃点简单的东西，尽早给自己一个完整的睡眠。'],
    ],
    'numb': [
      ['什么都提不起劲的时候，不是你冷漠，是太久没被补给了。', '先不做情绪判断，洗个热水澡或吃顿热饭，从身体开始恢复。'],
      ['好像隔着一层玻璃，这种钝钝的感觉也值得被记录。', '给自己一个很小的感官锚点：摸摸杯子的温度，或听听窗外的声音。'],
      ['先别逼自己「应该有什么感受」，慢一点就好。', '今天只完成一件最低限度的事，其余都算额外。'],
    ],
    'nostalgia': [
      ['想念一个人或一段时光，是心里还留着温度。', '如果愿意，给那个人发一句简单的问候；不方便就好好把这份想念收好。'],
      ['回忆被轻轻翻出来的时候，苦和甜常常在一起。', '把最记得的那个画面写下来，它曾经真实地照亮过你。'],
      ['会怀念，说明那段日子对你很重要。', '今天给自己放一首那时的歌，安静坐五分钟。'],
    ],
    'anxiety': [
      ['脑子里转个不停的时候，确实很耗人。', '把盘旋的念头一条条写在纸上，它们会变得没那么庞大。'],
      ['你不是在瞎担心，只是太想把事情做好了。', '只挑出今天能做的一件最小的事，其余先放到明天。'],
      ['心口发紧的时候，先别和它较劲。', '试着把呼气拉长，或出门走十分钟，让身体先松一松。'],
    ],
    'stress': [
      ['事情一件叠一件，绷着是身体在替你数着负荷。', '把待办写成清单，只圈出今天必须动的一件事，其余先划掉。'],
      ['要求很多、时间很少，这种挤压感很真实。', '给自己设一个 15 分钟的「什么都不安排」空隙，让呼吸先回来。'],
      ['你不是撑不住，是同时扛得太多了。', '看看哪一件事可以晚一点、或可以请人搭把手。'],
    ],
    'fear': [
      ['害怕的时候，身体是在努力保护你。', '先看看脚下，说出此刻看得见的三个东西，把自己带回现在。'],
      ['不确定让人紧绷，这种反应很自然。', '把最担心的结果写下来，再写一句「如果发生了我可以怎样」。'],
      ['不必假装不慌，承认害怕本身就能松一点。', '放慢呼气，比吸气长一点，连续做三轮。'],
    ],
    'anger': [
      ['生气说明某条边界被碰到了，这份情绪有它的理由。', '先不急着回应，慢慢数三次呼吸，让身体先降下来。'],
      ['你有权不高兴，不必先替别人找理由。', '把想说的话先写在备忘录里，等平静后再决定要不要发。'],
      ['这股火是真的，先让它有地方安放。', '走动几分钟或用力攥拳再松开，给情绪一个出口。'],
    ],
    'irritability': [
      ['一点小事就点火，多半是已经累到没有余量了。', '先离开那句话或那个场景两分钟，给神经系统降个温。'],
      ['烦躁常常不是冲着眼前的人来的。', '喝口水、松开下巴和肩膀，先照顾身体再处理事情。'],
      ['今天耐心被用得很快，这不代表你不好。', '把非必要的沟通推到明天，今晚少耗一点。'],
    ],
    'disgust': [
      ['有些事就是让人不舒服，你的排斥是有边界感的。', '先暂时离开那个让你不适的场景，哪怕只有五分钟。'],
      ['不喜欢就说不喜欢，这不需要向谁解释。', '用清水洗洗手或换件衣服，帮身体也切换一下状态。'],
      ['你很清楚自己不接受什么，这其实是一种清醒。', '把注意力转到一个让你觉得干净、舒服的小物件上。'],
    ],
    'shame': [
      ['难为情的时候，最想找个地方躲一下，这很正常。', '对自己说一句：谁都会有说错或尴尬的时候，不必反复回放。'],
      ['这份不自在，说明你很在意自己在别人眼里的样子。', '把目光移到手边一件具体的小事上，把自己带回当下。'],
      ['一次尴尬不等于整个人被否定了。', '今晚不再复盘那一幕，做一件让自己舒服的小事收尾。'],
    ],
  };

  /// 按情绪 key 与日记哈希选择一组不重复的共情/建议。
  static List<String> scriptFor(String key, String seed) {
    final groups = scripts[key] ?? scripts['calm']!;
    final index = seed.hashCode.abs() % groups.length;
    return groups[index];
  }
}
