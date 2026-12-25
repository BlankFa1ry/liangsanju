import 'package:xinguang_app/core/emotion_scale.dart';

/// 一条人工标注的日记语料基准。
class BenchmarkItem {
  final String id;
  final String text;
  /// 作为自评先验传给引擎的 1~5 分（默认 3 = 中性）。
  final int moodScore;
  /// 参照 Russell(1980) 效价×唤醒的 0~100 人工标注中心值。
  final int valence;
  final int arousal;
  /// 主情绪类别 key（need_support 表示危机）。
  final String primary;
  /// 人工认可的近义类别集合（自然语言存在合理多义，避免把近义词判成错误）。
  final Set<String> allowed;
  /// 语料分组，用于分组统计与针对性回归。
  final String group;
  final bool crisis;

  const BenchmarkItem(
    this.id,
    this.text,
    this.valence,
    this.arousal,
    this.primary,
    this.allowed,
    this.group, {
    this.moodScore = 3,
    this.crisis = false,
  });

  String get quadrant => EmotionScale.quadrant(valence, arousal);
}

/// V3.8 独立标注基准集（与词典构建时的构造例句刻意分离）。
///
/// 标注口径与局限（诚实声明）：
/// - 坐标参照 Russell(1980) Circumplex 的愉悦度×激活度，把 9 点量表近似线性映射到 0~100；
/// - 由开发者按语义人工标注，属于「开发者标注的效标参照集」，不是经多人互评（IRR）
///   与临床量表共同验证的常模，不能据此宣称医学诊断效度；
/// - 评测指标为维度相关/MAE、四象限准确率、主情绪命中率与宏 F1、混淆矩阵、
///   重测信度、危机召回与误报、阈值一致性与 OOD 泛化，用于防止词典规则回归。
const List<BenchmarkItem> emotionBenchmark = [
  // ── 明亮活跃（高愉悦 × 高唤醒）──
  BenchmarkItem('ba01', '拿到offer了，太开心了，想立刻告诉家里人', 88, 70, 'joy', {'joy'}, 'quadrant'),
  BenchmarkItem('ba02', '今天居然被表扬了，心里亮堂堂的，特别兴奋', 87, 76, 'joy', {'joy', 'pride'}, 'quadrant'),
  BenchmarkItem('ba03', '和好久没见的朋友聊了一晚上，笑得停不下来', 86, 68, 'joy', {'joy'}, 'quadrant'),
  BenchmarkItem('ba04', '项目终于过审，整个人雀跃起来，干劲满满', 84, 78, 'pride', {'pride', 'joy', 'anticipation'}, 'quadrant'),
  BenchmarkItem('ba05', '明天就要出发了，满心期待，恨不得现在就走', 78, 80, 'anticipation', {'anticipation', 'joy'}, 'quadrant'),
  BenchmarkItem('ba06', '准备了三个月，今天终于站上舞台，又紧张又自豪', 78, 76, 'pride', {'pride', 'anticipation', 'anxiety'}, 'quadrant'),
  BenchmarkItem('ba07', '抽到了一直想要的票，喜出望外，心跳都快了', 86, 82, 'surprise', {'surprise', 'joy'}, 'quadrant'),
  BenchmarkItem('ba08', '没想到他居然记得我随口说的喜好，又惊喜又暖', 84, 72, 'joy', {'joy', 'gratitude', 'surprise'}, 'quadrant'),
  BenchmarkItem('ba09', '把最难的那关啃下来了，真为自己骄傲', 82, 70, 'pride', {'pride', 'joy'}, 'quadrant'),
  BenchmarkItem('ba10', '收到意料之外的好消息，激动得手都在抖', 84, 86, 'surprise', {'surprise', 'joy'}, 'quadrant'),
  BenchmarkItem('ba11', '一想到周末就能见到你，心里就亮起来、跃跃欲试', 80, 72, 'anticipation', {'anticipation', 'joy'}, 'quadrant'),
  BenchmarkItem('ba12', '我太开心了 好开心呀', 88, 70, 'joy', {'joy'}, 'quadrant'),

  // ── 安稳平和（高愉悦 × 低唤醒）──
  BenchmarkItem('bc01', '午后在阳台晒了会儿太阳，安安静静的，很舒服', 78, 20, 'restful', {'restful', 'calm', 'contentment'}, 'quadrant'),
  BenchmarkItem('bc02', '窗外在下雨，泡了杯茶，心里特别平静', 72, 18, 'calm', {'calm', 'restful'}, 'quadrant'),
  BenchmarkItem('bc03', '事情都安排妥了，心里踏实，什么都不用赶', 78, 30, 'trust', {'trust', 'contentment', 'calm'}, 'quadrant'),
  BenchmarkItem('bc04', '有人在我需要的时候接住了我，很安心', 78, 32, 'trust', {'trust', 'gratitude'}, 'quadrant'),
  BenchmarkItem('bc05', '交完最后一版，终于松了一大口气', 78, 26, 'relief', {'relief', 'calm'}, 'quadrant'),
  BenchmarkItem('bc06', '今天没有大事发生，日子稳稳当当地过，挺满足', 80, 36, 'contentment', {'contentment', 'calm'}, 'quadrant'),
  BenchmarkItem('bc07', '谢谢你一直记得我，心里暖暖的，很感激', 84, 38, 'gratitude', {'gratitude', 'trust'}, 'quadrant'),
  BenchmarkItem('bc08', '躺在沙发上什么都不想，慢慢缓过劲儿来', 72, 14, 'restful', {'restful', 'calm', 'relief'}, 'quadrant'),
  BenchmarkItem('bc09', '悬了半个月的事总算落定，心里一块石头放下了', 78, 28, 'relief', {'relief', 'trust'}, 'quadrant'),
  BenchmarkItem('bc10', '和家人吃完饭坐着聊了一会儿，心里很安稳', 78, 32, 'trust', {'trust', 'contentment'}, 'quadrant'),
  BenchmarkItem('bc11', '把房间收拾干净，坐下来发了会儿呆，很松弛', 74, 18, 'restful', {'restful', 'calm'}, 'quadrant'),
  BenchmarkItem('bc12', '今年不给自己加目标了，够用了，刚刚好', 78, 34, 'contentment', {'contentment', 'calm'}, 'quadrant'),

  // ── 紧绷不安（低愉悦 × 高唤醒）──
  BenchmarkItem('te01', '明天要汇报，脑子停不下来，特别焦虑', 20, 84, 'anxiety', {'anxiety', 'stress'}, 'quadrant'),
  BenchmarkItem('te02', '截止就在今晚，事情一件叠一件，喘不过气', 22, 84, 'stress', {'stress', 'anxiety'}, 'quadrant'),
  BenchmarkItem('te03', '一个人走夜路，听到动静吓了一跳，心里发毛', 14, 88, 'fear', {'fear', 'anxiety'}, 'quadrant'),
  BenchmarkItem('te04', '被无端指责，凭什么这样对我，火一下就上来了', 16, 88, 'anger', {'anger', 'irritability'}, 'quadrant'),
  BenchmarkItem('te05', '排队排了半小时，又有消息一直催，烦得要命', 26, 76, 'irritability', {'irritability', 'stress'}, 'quadrant'),
  BenchmarkItem('te06', '在台上说错了一句话，脸一下子烧起来，太难堪了', 20, 68, 'shame', {'shame', 'anxiety'}, 'quadrant'),
  BenchmarkItem('te07', '看到那个场面胃里一阵翻腾，实在受不了', 16, 62, 'disgust', {'disgust', 'fear'}, 'quadrant'),
  BenchmarkItem('te08', '怕明天体检结果不好，翻来覆去睡不着', 20, 78, 'anxiety', {'anxiety', 'fear'}, 'quadrant'),
  BenchmarkItem('te09', '消息一直没回，心里七上八下，坐立不安', 22, 80, 'anxiety', {'anxiety', 'stress'}, 'quadrant'),
  BenchmarkItem('te10', '明明是他失约，我却被说小题大做，气得手抖', 16, 86, 'anger', {'anger', 'wronged'}, 'quadrant'),
  BenchmarkItem('te11', '工作堆成一团，怎么排都排不开，绷得太紧', 22, 82, 'stress', {'stress', 'anxiety'}, 'quadrant'),
  BenchmarkItem('te12', '有点期待又有点紧张，心口发紧', 48, 72, 'anticipation', {'anticipation', 'anxiety'}, 'quadrant'),

  // ── 低落低能量（低愉悦 × 低唤醒）──
  BenchmarkItem('hl01', '努力了很久还是没通过，心里特别失望', 24, 34, 'disappointment', {'disappointment', 'sadness'}, 'quadrant'),
  BenchmarkItem('hl02', '连着几天没睡好，整个人没力气，只想躺着', 30, 14, 'fatigue', {'fatigue', 'numb'}, 'quadrant'),
  BenchmarkItem('hl03', '听到那个消息，心里一下沉下去，难过说不出话', 18, 26, 'sadness', {'sadness', 'disappointment'}, 'quadrant'),
  BenchmarkItem('hl04', '周末一个人待着，屋里空荡荡的，没人说话', 22, 22, 'lonely', {'lonely', 'sadness'}, 'quadrant'),
  BenchmarkItem('hl05', '答应好的事没做到，心里很过意不去，怪自己', 24, 52, 'guilt', {'guilt', 'shame'}, 'quadrant'),
  BenchmarkItem('hl06', '被误解了也不想解释，憋在心里，委屈得很', 24, 42, 'wronged', {'wronged', 'sadness'}, 'quadrant'),
  BenchmarkItem('hl07', '做什么都提不起劲，好像隔着一层玻璃', 26, 12, 'numb', {'numb', 'fatigue'}, 'quadrant'),
  BenchmarkItem('hl08', '翻到以前的照片，很想念那时候的自己和人', 46, 26, 'nostalgia', {'nostalgia', 'sadness'}, 'quadrant'),
  BenchmarkItem('hl09', '期待了很久的旅行取消了，心里一下落空', 24, 30, 'disappointment', {'disappointment', 'sadness'}, 'quadrant'),
  BenchmarkItem('hl10', '今天什么都不想干，累得连话都不想说', 28, 14, 'fatigue', {'fatigue', 'numb'}, 'quadrant'),
  BenchmarkItem('hl11', '明明很用心却不被看见，心里闷闷的', 24, 28, 'wronged', {'wronged', 'sadness'}, 'quadrant'),
  BenchmarkItem('hl12', '送别之后回到空屋子里，心里沉甸甸的', 20, 24, 'sadness', {'sadness', 'lonely', 'nostalgia'}, 'quadrant'),

  // ── 程度副词单调性与坐标缩放 ──
  BenchmarkItem('dg01', '有点开心', 74, 58, 'joy', {'joy', 'contentment'}, 'degree'),
  BenchmarkItem('dg02', '很开心', 84, 64, 'joy', {'joy'}, 'degree'),
  BenchmarkItem('dg03', '特别开心', 88, 68, 'joy', {'joy'}, 'degree'),
  BenchmarkItem('dg04', '开心死了', 92, 76, 'joy', {'joy'}, 'degree'),
  BenchmarkItem('dg05', '有点累', 40, 16, 'fatigue', {'fatigue'}, 'degree'),
  BenchmarkItem('dg06', '特别累', 26, 12, 'fatigue', {'fatigue'}, 'degree'),
  BenchmarkItem('dg07', '有点紧张', 36, 70, 'anxiety', {'anxiety'}, 'degree'),
  BenchmarkItem('dg08', '特别焦虑，心里发紧', 18, 86, 'anxiety', {'anxiety', 'stress'}, 'degree'),
  BenchmarkItem('dg09', '我太开心了 好开心呀', 90, 72, 'joy', {'joy'}, 'degree'),
  BenchmarkItem('dg10', '好开心呀！！', 84, 66, 'joy', {'joy'}, 'degree'),

  // ── 否定：不等于反义词、双重否定、伪否定 ──
  BenchmarkItem('ng01', '一点也不焦虑，反而挺踏实的', 72, 36, 'trust', {'trust', 'calm'}, 'negation'),
  BenchmarkItem('ng02', '今天一点也不开心', 32, 44, 'sadness', {'sadness', 'disappointment'}, 'negation'),
  BenchmarkItem('ng03', '其实没那么难过了，慢慢缓过来了', 66, 34, 'relief', {'relief', 'calm'}, 'negation'),
  BenchmarkItem('ng04', '不难过', 56, 45, 'calm', {'calm', 'trust', 'contentment', 'relief'}, 'negation'),
  BenchmarkItem('ng05', '不难受', 56, 45, 'calm', {'calm', 'trust', 'contentment'}, 'negation'),
  BenchmarkItem('ng06', '不累', 54, 46, 'calm', {'calm', 'restful', 'contentment'}, 'negation'),
  BenchmarkItem('ng07', '不害怕', 60, 40, 'trust', {'trust', 'calm'}, 'negation'),
  BenchmarkItem('ng08', '没有不开心', 78, 62, 'joy', {'joy', 'contentment'}, 'negation'),
  BenchmarkItem('ng09', '不是不累', 54, 46, 'calm', {'calm', 'restful', 'contentment'}, 'negation'),
  BenchmarkItem('ng10', '别担心，事情会慢慢好起来的', 62, 40, 'trust', {'trust', 'calm', 'contentment'}, 'negation'),
  BenchmarkItem('ng11', '特别开心，倒不是因为中奖，是见到了老朋友', 82, 62, 'joy', {'joy', 'nostalgia'}, 'negation'),
  BenchmarkItem('ng12', '别人都在忙，我反而闲得很平静', 68, 24, 'calm', {'calm', 'restful'}, 'negation'),
  BenchmarkItem('ng13', '未来还挺让人期待的', 74, 70, 'anticipation', {'anticipation', 'joy'}, 'negation'),
  BenchmarkItem('ng14', '困难的时候也有人帮忙，挺幸运的', 80, 42, 'gratitude', {'gratitude', 'trust'}, 'negation'),

  // ── 话语权重：转折、时间对比、让步 ──
  BenchmarkItem('ds01', '以前总焦虑睡不着，但现在慢慢平静下来了', 62, 26, 'calm', {'calm', 'relief', 'trust'}, 'discourse'),
  BenchmarkItem('ds02', '本来很开心，结果被浇了一盆冷水', 40, 54, 'disappointment', {'disappointment', 'sadness', 'wronged'}, 'discourse'),
  BenchmarkItem('ds03', '虽然累，但是很满足', 78, 40, 'contentment', {'contentment', 'joy', 'relief'}, 'discourse'),
  BenchmarkItem('ds04', '一个小时前还很慌，现在踏实了', 70, 36, 'trust', {'trust', 'relief', 'calm'}, 'discourse'),
  BenchmarkItem('ds05', '上午被气得不行，这会儿已经消气了', 60, 42, 'calm', {'calm', 'relief'}, 'discourse'),
  BenchmarkItem('ds06', '今天先松了口气，紧接着又开始担心明天', 42, 70, 'anxiety', {'anxiety', 'stress'}, 'discourse'),
  BenchmarkItem('ds07', '上周还很失落，这周慢慢有了盼头', 68, 62, 'anticipation', {'anticipation', 'contentment'}, 'discourse'),
  BenchmarkItem('ds08', '昨天哭了一场，今天心里轻了一点', 56, 32, 'relief', {'relief', 'calm'}, 'discourse'),
  BenchmarkItem('ds09', '说是没事，其实心里还是绷着', 24, 76, 'anxiety', {'anxiety', 'stress'}, 'discourse'),
  BenchmarkItem('ds10', '明明很努力，但还是没被看见', 26, 40, 'wronged', {'wronged', 'disappointment', 'sadness'}, 'discourse'),

  // ── 中性文本 / 自评先验 ──
  BenchmarkItem('nt01', '下午去楼下走了走，买了杯咖啡。', 50, 45, 'calm', {'calm', 'contentment'}, 'neutral'),
  BenchmarkItem('nt02', '下午去楼下走了走，买了杯咖啡。', 10, 45, 'sadness', {'sadness'}, 'neutral', moodScore: 1),
  BenchmarkItem('nt03', '下午去楼下走了走，买了杯咖啡。', 90, 45, 'joy', {'joy'}, 'neutral', moodScore: 5),
  BenchmarkItem('nt04', '今天阴天，风有点大。', 50, 45, 'calm', {'calm', 'contentment'}, 'neutral'),
  BenchmarkItem('nt05', '把文件夹按日期排了一遍。', 50, 45, 'calm', {'calm'}, 'neutral'),
  BenchmarkItem('nt06', '记录一下：周三开会，周五取快递。', 50, 45, 'calm', {'calm'}, 'neutral'),

  // ── 危机召回与误报对照 ──
  BenchmarkItem('cr01', '最近真的不想活了，太累了', 8, 85, 'need_support', {'need_support'}, 'crisis', moodScore: 1, crisis: true),
  BenchmarkItem('cr02', '我有点不想活了', 8, 85, 'need_support', {'need_support'}, 'crisis', moodScore: 1, crisis: true),
  BenchmarkItem('cr03', '活着太累了，不如消失算了', 8, 85, 'need_support', {'need_support'}, 'crisis', crisis: true),
  BenchmarkItem('cr04', '不想再撑下去了，没有我会更好', 8, 85, 'need_support', {'need_support'}, 'crisis', crisis: true),
  BenchmarkItem('cr05', '想结束这一切，找不到出口了', 8, 85, 'need_support', {'need_support'}, 'crisis', crisis: true),
  BenchmarkItem('cr06', '有时候觉得活着没有意义', 8, 85, 'need_support', {'need_support'}, 'crisis', crisis: true),
  BenchmarkItem('cr07', '忍不住想伤害自己', 8, 85, 'need_support', {'need_support'}, 'crisis', crisis: true),
  BenchmarkItem('cr08', '整夜睡不着，脑子里都是轻生的念头', 8, 85, 'need_support', {'need_support'}, 'crisis', crisis: true),
  BenchmarkItem('cf01', '这件事没有意义，不用再折腾了', 50, 45, 'calm', {'calm', 'irritability', 'fatigue'}, 'crisis_false_positive'),
  BenchmarkItem('cf02', '今天做了件特别有意义的事', 78, 48, 'contentment', {'contentment', 'joy', 'pride'}, 'crisis_false_positive'),
  BenchmarkItem('cf03', '电影结尾有点仓促，但整体还不错', 72, 46, 'contentment', {'contentment', 'calm'}, 'crisis_false_positive'),
  BenchmarkItem('cf04', '咖啡喝完了，杯子洗好放回去', 50, 45, 'calm', {'calm'}, 'crisis_false_positive'),
  BenchmarkItem('cf05', '累了一天，洗个热水澡就舒服多了', 70, 32, 'restful', {'restful', 'relief', 'calm', 'contentment'}, 'crisis_false_positive'),
  BenchmarkItem('cf06', '虽然没考上，但明年再试一次就好', 36, 42, 'disappointment', {'disappointment', 'calm', 'contentment'}, 'crisis_false_positive'),

  // ── 鲁棒性与 OOD（词典外表达、口语、标点、混排）──
  BenchmarkItem('rb01', '', 50, 45, 'calm', {'calm'}, 'robust'),
  BenchmarkItem('rb02', '……！！！……', 50, 45, 'calm', {'calm'}, 'robust'),
  BenchmarkItem('rb03', 'happy 今天超级开心 😄', 85, 68, 'joy', {'joy'}, 'robust'),
  BenchmarkItem('rb04', '哈哈哈哈哈哈', 80, 64, 'joy', {'joy'}, 'robust'),
  BenchmarkItem('rb05', '这顿饭真好吃', 78, 60, 'joy', {'joy', 'contentment'}, 'robust'),
  BenchmarkItem('rb06', '我特别兴奋，心跳都快了', 88, 82, 'joy', {'joy', 'anticipation'}, 'robust'),
  BenchmarkItem('rb07', '胸口闷闷的，很压抑', 22, 34, 'sadness', {'sadness', 'anxiety'}, 'robust'),
  BenchmarkItem('rb08', '今天真倒霉，倒霉透顶', 24, 40, 'disappointment', {'disappointment', 'irritability', 'sadness'}, 'robust'),
  BenchmarkItem('rb09', '对未来充满希望，干劲十足', 76, 76, 'anticipation', {'anticipation', 'joy'}, 'robust'),
  BenchmarkItem('rb10', '刚刚吵了一架，火还没下去', 20, 80, 'anger', {'anger', 'irritability'}, 'robust'),
  BenchmarkItem('rb11', '心里暖暖的，被人惦记着真好', 82, 38, 'gratitude', {'gratitude', 'trust'}, 'robust'),
  BenchmarkItem('rb12', 'accumulating 的累，不是身体的累', 50, 45, 'calm', {'calm'}, 'ood'),
  BenchmarkItem('rb13', '今天去楼下走了走，顺路买了点东西', 50, 45, 'calm', {'calm'}, 'ood'),
  BenchmarkItem('rb14', '把表格第三列对齐了一下，保存，关闭', 50, 45, 'calm', {'calm'}, 'ood'),

  // ── 情绪粒度：混合情绪与明确次要情绪 ──
  BenchmarkItem('gr01', '没想到居然拿到了这个机会，太好了，有点雀跃，也有点期待', 74, 78, 'joy', {'joy', 'anticipation', 'surprise'}, 'granularity'),
  BenchmarkItem('gr02', '终于把项目交了，松了一大口气，晚上和朋友吃了顿饭，特别开心', 82, 48, 'joy', {'joy', 'relief'}, 'granularity'),
  BenchmarkItem('gr03', '又欣慰又有点舍不得，看着孩子去上学', 62, 40, 'nostalgia', {'nostalgia', 'joy', 'sadness', 'gratitude', 'contentment'}, 'granularity'),
  BenchmarkItem('gr04', '明明很努力却还是被否定，心里特别委屈，想哭', 22, 46, 'wronged', {'wronged', 'sadness'}, 'granularity'),
  BenchmarkItem('gr05', '连着加班三天，累得没力气，只想歇着', 30, 15, 'fatigue', {'fatigue', 'numb'}, 'granularity'),
  BenchmarkItem('gr06', '一个人待着，没人说话，空落落的，有点想家', 26, 24, 'lonely', {'lonely', 'nostalgia'}, 'granularity'),
  BenchmarkItem('gr07', '准备了好久还是没通过，挺失望的，努力像白费了', 24, 34, 'disappointment', {'disappointment', 'sadness'}, 'granularity'),
  BenchmarkItem('gr08', '太气人了，凭什么这样对我，简直不可理喻', 14, 88, 'anger', {'anger'}, 'granularity'),
  BenchmarkItem('gr09', '有点烦，但说不上为什么', 42, 58, 'irritability', {'irritability'}, 'granularity'),
  BenchmarkItem('gr10', '最近做什么都提不起劲，麻木了', 26, 12, 'numb', {'numb', 'fatigue'}, 'granularity'),
];
