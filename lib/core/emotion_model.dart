import 'package:material_ui/material_ui.dart';

/// 情绪分类体系：
/// - 基础层采用 Plutchik(1980) 八种基本情绪；
/// - 扩展层补充中文日常高频复合状态（归属基本情绪的两极或组合）；
/// - 二维坐标采用 Russell(1980) Circumplex 模型：Valence(效价) × Arousal(唤醒度)。
class EmotionDef {
  final String key;
  final String label;
  final String en;
  final bool isCore;
  final int valence; // 0~100
  final int arousal; // 0~100
  final Color color;
  final String parent; // 所属 Plutchik 基本情绪 key

  const EmotionDef({
    required this.key,
    required this.label,
    required this.en,
    required this.isCore,
    required this.valence,
    required this.arousal,
    required this.color,
    required this.parent,
  });
}

class EmotionCatalog {
  EmotionCatalog._();

  static const List<EmotionDef> all = [
    // ── Plutchik 八种基本情绪 ──
    EmotionDef(
      key: 'joy', label: '喜悦', en: 'Joy', isCore: true,
      valence: 88, arousal: 68, color: Color(0xFFE8A24A), parent: 'joy',
    ),
    EmotionDef(
      key: 'trust', label: '信任', en: 'Trust', isCore: true,
      valence: 74, arousal: 36, color: Color(0xFF6DAE9B), parent: 'trust',
    ),
    EmotionDef(
      key: 'anticipation', label: '期待', en: 'Anticipation', isCore: true,
      valence: 72, arousal: 74, color: Color(0xFFD9A05B), parent: 'anticipation',
    ),
    EmotionDef(
      key: 'surprise', label: '惊讶', en: 'Surprise', isCore: true,
      valence: 52, arousal: 90, color: Color(0xFF9C8CC4), parent: 'surprise',
    ),
    EmotionDef(
      key: 'sadness', label: '悲伤', en: 'Sadness', isCore: true,
      valence: 18, arousal: 28, color: Color(0xFF6E8CAF), parent: 'sadness',
    ),
    EmotionDef(
      key: 'disgust', label: '厌恶', en: 'Disgust', isCore: true,
      valence: 16, arousal: 56, color: Color(0xFF8E9A6F), parent: 'disgust',
    ),
    EmotionDef(
      key: 'anger', label: '愤怒', en: 'Anger', isCore: true,
      valence: 16, arousal: 88, color: Color(0xFFD46A5A), parent: 'anger',
    ),
    EmotionDef(
      key: 'fear', label: '恐惧', en: 'Fear', isCore: true,
      valence: 14, arousal: 86, color: Color(0xFF847CA8), parent: 'fear',
    ),

    // ── 中文日常高频复合/状态（映射至基本情绪）──
    EmotionDef(
      key: 'calm', label: '平静', en: 'Calm', isCore: false,
      valence: 62, arousal: 18, color: Color(0xFF5B9A8B), parent: 'trust',
    ),
    EmotionDef(
      key: 'fatigue', label: '疲惫', en: 'Fatigue', isCore: false,
      valence: 32, arousal: 15, color: Color(0xFF9B8FA6), parent: 'sadness',
    ),
    EmotionDef(
      key: 'anxiety', label: '焦虑', en: 'Anxiety', isCore: false,
      valence: 22, arousal: 82, color: Color(0xFFB07FA0), parent: 'fear',
    ),
    EmotionDef(
      key: 'wronged', label: '委屈', en: 'Wronged', isCore: false,
      valence: 26, arousal: 46, color: Color(0xFF8A93B8), parent: 'sadness',
    ),
    EmotionDef(
      key: 'relief', label: '释然', en: 'Relief', isCore: false,
      valence: 78, arousal: 26, color: Color(0xFF6FB3A2), parent: 'joy',
    ),
    EmotionDef(
      key: 'gratitude', label: '感恩', en: 'Gratitude', isCore: false,
      valence: 84, arousal: 38, color: Color(0xFFE0B86A), parent: 'trust',
    ),
    EmotionDef(
      key: 'lonely', label: '孤独', en: 'Lonely', isCore: false,
      valence: 22, arousal: 24, color: Color(0xFF7F8FA6), parent: 'sadness',
    ),
    EmotionDef(
      key: 'guilt', label: '内疚', en: 'Guilt', isCore: false,
      valence: 24, arousal: 54, color: Color(0xFF9E8C78), parent: 'disgust',
    ),
  ];

  static final Map<String, EmotionDef> byKey = {
    for (final e in all) e.key: e,
  };

  static String labelOf(String key) => byKey[key]?.label ?? key;
  static Color colorOf(String key) =>
      byKey[key]?.color ?? const Color(0xFF5B9A8B);

  static EmotionDef? of(String key) => byKey[key];

  /// 8 类基本情绪（供情绪轮主展示）。
  static List<EmotionDef> get core => all.where((e) => e.isCore).toList();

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
        return 'joy';
      default:
        return 'gratitude';
    }
  }

  /// 把自评 1~5 映射为 Russell Valence 锚点（0~100）。
  static int valenceFromMood(int moodScore) =>
      (((moodScore.clamp(1, 5) - 1) / 4) * 80 + 10).round();

  /// 每条情绪各 3 组差异化共情与建议，按日记内容哈希轮换，避免千篇一律。
  static const Map<String, List<List<String>>> scripts = {
    'joy': [
      ['这份轻快从文字里透出来，值得被认真收藏。', '把今天让你笑出来的那个瞬间，再多停留十秒。'],
      ['读到这些，也能感受到你心里亮起来的那一下。', '给自己一个小小的庆祝，哪怕只是安静地伸个懒腰。'],
      ['今天有好事情发生，你愿意把它写下来，真好。', '把这份好心情分给一个想到的人，或留给明天的自己。'],
    ],
    'trust': [
      ['字里行间有一份踏实，好像心里落稳了一块。', '记下这份安心来自谁或哪件事，下次需要时可以回看。'],
      ['你正在被好好支撑着，这种感觉很珍贵。', '也许可以轻轻对那份支持说一句谢谢，不必郑重。'],
      ['这份稳定感不是凭空来的，是你一点点经营出来的。', '今晚给自己留一段不被打扰的时间，延续这份安稳。'],
    ],
    'anticipation': [
      ['心里有个盼头的时候，连日常都会变得有光。', '把最期待的一件小事写成一个具体动作，慢慢靠近它。'],
      ['你已经在朝某个方向轻轻迈步了。', '不必催自己太快，今天先完成最小的一步就好。'],
      ['这份跃跃欲试，本身就很动人。', '为这份期待留一页空白，过几天回来看看它长成了什么样。'],
    ],
    'surprise': [
      ['生活偶尔递来意料之外的东西，你接住了它。', '给自己一点时间缓一缓，不必急着给这件事下结论。'],
      ['有些意外会让一天突然换了颜色。', '先深呼吸一次，等心跳平稳再决定怎么回应。'],
      ['这一刻的意外被你如实记下了，很清醒。', '喝口水，把感受放一放，明天再看或许会有新理解。'],
    ],
    'sadness': [
      ['难过不需要被快点解决，它只是想被你看见。', '先把手边的事放一放，给自己倒杯温水，允许今天慢一点。'],
      ['愿意把沉甸甸的部分写下来，已经很不容易了。', '找一件不用动脑的小事做，比如洗个热水脸或听一首熟悉的歌。'],
      ['这份失落是真的，不必劝自己「应该没事」。', '如果愿意，可以联系一个让你放松的人，不用说太多。'],
    ],
    'disgust': [
      ['有些事就是让人不舒服，你的排斥是有边界感的。', '先暂时离开那个让你不适的场景，哪怕只有五分钟。'],
      ['不喜欢就说不喜欢，这不需要向谁解释。', '用清水洗洗手或换件衣服，帮身体也切换一下状态。'],
      ['你很清楚自己不接受什么，这其实是一种清醒。', '把注意力转到一个让你觉得干净、舒服的小物件上。'],
    ],
    'anger': [
      ['生气说明某条边界被碰到了，这份情绪有它的理由。', '先不急着回应，慢慢数三次呼吸，让身体先降下来。'],
      ['你有权不高兴，不必先替别人找理由。', '把想说的话先写在备忘录里，等平静后再决定要不要发。'],
      ['这股火是真的，先让它有地方安放。', '走动几分钟或用力攥拳再松开，给情绪一个出口。'],
    ],
    'fear': [
      ['害怕的时候，身体是在努力保护你。', '先看看脚下，说出此刻看得见的三个东西，把自己带回现在。'],
      ['不确定让人紧绷，这种反应很自然。', '把最担心的结果写下来，再写一句「如果发生了我可以怎样」。'],
      ['不必假装不慌，承认害怕本身就能松一点。', '放慢呼气，比吸气长一点，连续做三轮。'],
    ],
    'calm': [
      ['文字里有一种平稳的节奏，慢慢来就好。', '给自己留五分钟不被打扰的时间，听听呼吸或看看窗外。'],
      ['今天没有大起大落，这样也很好。', '把这份平稳记下来，忙乱的时候可以回来翻一翻。'],
      ['安静本身也是一种休息。', '今晚早一点放下手机，让身体跟着这份节奏慢下来。'],
    ],
    'fatigue': [
      ['累不是懒，是身体在认真地提醒你。', '今天允许自己少做一件非必要的事，先补一点休息。'],
      ['撑了这么久，能停下来写几句已经很体贴自己了。', '把肩膀松下来，闭眼两分钟，什么都不用想。'],
      ['电量见底的时候，先充电，别再硬扛。', '喝点温水、吃点简单的东西，尽早给自己一个完整的睡眠。'],
    ],
    'anxiety': [
      ['脑子里转个不停的时候，确实很耗人。', '把盘旋的念头一条条写在纸上，它们会变得没那么庞大。'],
      ['你不是在瞎担心，只是太想把事情做好了。', '只挑出今天能做的一件最小的事，其余先放到明天。'],
      ['心口发紧的时候，先别和它较劲。', '试着把呼气拉长，或出门走十分钟，让身体先松一松。'],
    ],
    'wronged': [
      ['被误解的滋味不好受，你不必急着大度。', '先把事实和感受分开写两句，替自己把话说清楚。'],
      ['你的委屈是成立的，不需要别人立刻认同。', '给自己一句站在这边的话：我听见我了。'],
      ['愿意把委屈留在这里，而不是憋着，很不容易。', '今天做一件只为自己舒服的小事，不用照顾任何人的情绪。'],
    ],
    'relief': [
      ['绷着的那根弦终于松了，替你松一口气。', '好好记住这个放下的瞬间，以后紧绷时它能帮上忙。'],
      ['悬着的心落回原处，这份轻盈很宝贵。', '喝点喜欢的饮料，让身体也一起确认「过去了」。'],
      ['原来可以不用一直扛着，真好。', '今晚早些休息，把力气慢慢还给自己。'],
    ],
    'gratitude': [
      ['能留意到值得感谢的细节，是心里有光的表现。', '把这份感谢写给那个人，或只是认真在心里默念一次。'],
      ['温柔被你接住了，也流到了文字里。', '把这件小事记在心里，它会在普通日子里继续发光。'],
      ['今天有一份被照到的感觉，真好。', '也许你也可以成为某个人的那份小小光亮。'],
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
  };

  /// 按情绪 key 与日记哈希选择一组不重复的共情/建议。
  static List<String> scriptFor(String key, String seed) {
    final groups = scripts[key] ?? scripts['calm']!;
    final index = seed.hashCode.abs() % groups.length;
    return groups[index];
  }
}
