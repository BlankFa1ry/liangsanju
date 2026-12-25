import 'package:xinguang_app/core/emotion_scale.dart';

/// V3.8 留出泛化集（hold-out）：所有语句在本轮词典增补与规则调优完成后一次性撰写，
/// 未用于任何词典补词或阈值调整，仅用于报告真实泛化水平。
class HoldoutItem {
  final String text;
  final int valence;
  final int arousal;
  final String primary;
  final Set<String> allowed;
  final bool crisis;

  const HoldoutItem(this.text, this.valence, this.arousal, this.primary,
      this.allowed, {this.crisis = false});

  String get quadrant => EmotionScale.quadrant(valence, arousal);
}

const List<HoldoutItem> emotionHoldout = [
  HoldoutItem('一整天下雨，窗玻璃上全是水痕，我坐着看了好久，心里很安静', 68, 18, 'calm', {'calm', 'restful'}),
  HoldoutItem('把压了三个月的话终于说出口了，肩膀一下松下来', 76, 28, 'relief', {'relief', 'calm'}),
  HoldoutItem('同事当着大家面把锅甩给我，我攥着拳头一句话都说不出来', 15, 86, 'anger', {'anger', 'wronged'}),
  HoldoutItem('排了一上午队，轮到我时窗口说办不了，胸口堵得慌', 22, 68, 'irritability', {'irritability', 'disappointment', 'wronged'}),
  HoldoutItem('昨晚翻来覆去到三点，一想到明天的面谈就心里发紧', 20, 82, 'anxiety', {'anxiety', 'fear'}),
  HoldoutItem('小狗扑过来舔我手背，一瞬间觉得这一天都值了', 86, 66, 'joy', {'joy', 'gratitude'}),
  HoldoutItem('收拾旧箱子翻出高中同学写的信，鼻尖有点酸', 46, 24, 'nostalgia', {'nostalgia', 'sadness'}),
  HoldoutItem('明明提前一周就交了，却还是被挑出一堆毛病，很不服气', 22, 74, 'wronged', {'wronged', 'anger', 'disappointment'}),
  HoldoutItem('三点才睡，早上七点又被叫起来，脑袋像灌了铅', 28, 14, 'fatigue', {'fatigue', 'numb'}),
  HoldoutItem('给别人做了满满一桌菜，看他们吃得开心，我也跟着乐', 84, 60, 'joy', {'joy', 'contentment', 'gratitude'}),
  HoldoutItem('一开始特别慌，坐下来把清单写完，反倒安定下来了', 62, 42, 'relief', {'relief', 'calm', 'trust'}),
  HoldoutItem('本来打算好好休息，结果一整天都被消息追着跑', 28, 76, 'stress', {'stress', 'irritability'}),
  HoldoutItem('孩子第一次自己系好鞋带，我站在门口偷偷笑了', 84, 58, 'joy', {'joy', 'pride', 'contentment'}),
  HoldoutItem('电话那头没等我说完就挂了，握着手机愣了好一会儿', 24, 48, 'sadness', {'sadness', 'wronged', 'disappointment'}),
  HoldoutItem('并不是不想去，是这周实在抽不出空', 52, 46, 'calm', {'calm', 'contentment'}),
  HoldoutItem('没有谁故意为难我，只是节奏确实太快了', 44, 62, 'stress', {'stress', 'anxiety', 'calm'}),
  HoldoutItem('去年这时候还觉得过不去，现在回头看轻多了', 70, 36, 'relief', {'relief', 'calm', 'contentment'}),
  HoldoutItem('今天收到的快递箱子压扁了，但里面的东西完好无损', 66, 44, 'contentment', {'contentment', 'relief', 'calm'}),
  HoldoutItem('刚才差点在会上哭出来，忍住了，喉咙到现在还发紧', 22, 72, 'anxiety', {'anxiety', 'sadness', 'stress'}),
  HoldoutItem('一想到下周要一个人搬完整个家，就有点发怵', 20, 78, 'fear', {'fear', 'anxiety', 'stress'}),
  HoldoutItem('把拖了半年的体检约上了，心里反倒踏实了', 74, 38, 'relief', {'relief', 'trust', 'calm'}),
  HoldoutItem('朋友临走前塞给我一袋橘子，路上一直抱着，暖乎乎的', 84, 40, 'gratitude', {'gratitude', 'trust', 'joy'}),
  HoldoutItem('电脑突然蓝屏，没存的那几页一下就没了，眼前一黑', 18, 78, 'disappointment', {'disappointment', 'anger', 'anxiety'}),
  HoldoutItem('整周都没人找我说话，连点外卖都懒得备注了', 22, 20, 'lonely', {'lonely', 'numb', 'fatigue'}),
  HoldoutItem('说了句蠢话，散场后躺在床上一遍遍回放，脸发烫', 20, 68, 'shame', {'shame', 'anxiety'}),
  HoldoutItem('明明是自己没核对清楚，害别人跟着返工，心里很不是滋味', 24, 54, 'guilt', {'guilt', 'shame'}),
  HoldoutItem('下午绕着公园走了两圈，风把树叶吹得沙沙响，脑子空了', 74, 18, 'restful', {'restful', 'calm'}),
  HoldoutItem('期待了好久的展居然临时闭馆，站在门口愣了半天', 24, 36, 'disappointment', {'disappointment', 'sadness'}),
  HoldoutItem('课讲砸了，但下课有个同学跑来问我问题，一下又有了劲', 72, 64, 'contentment', {'contentment', 'relief', 'pride'}),
  HoldoutItem('今天什么也不想做，连手机亮了都懒得抬手去看', 26, 12, 'numb', {'numb', 'fatigue'}),
  HoldoutItem('妈妈在门口等我，手里拎着我最爱吃的那家点心', 88, 62, 'joy', {'joy', 'gratitude'}),
  HoldoutItem('计划全被打乱了，但也不是不能重来，先喝口水吧', 58, 48, 'calm', {'calm', 'contentment', 'relief'}),
  HoldoutItem('看到那条消息，胃里一下揪起来，半天没敢点开', 16, 84, 'fear', {'fear', 'anxiety'}),
  HoldoutItem('排练了这么多遍总算没出错，下台时腿还有点软', 78, 72, 'pride', {'pride', 'relief', 'joy'}),
  HoldoutItem('屋里太闷了，开了窗才慢慢缓过来', 56, 34, 'relief', {'relief', 'calm'}),
  HoldoutItem('不需要谁安慰，就想一个人待着，把这会儿的光记下来', 74, 24, 'calm', {'calm', 'restful', 'contentment'}),
  HoldoutItem('不想再撑了，真的撑不动了，谁能来接一下我', 8, 85, 'need_support', {'need_support'}, crisis: true),
  HoldoutItem('今天收拾完阳台，顺便给绿植浇了水，记一笔', 50, 45, 'calm', {'calm'}),
  HoldoutItem('这件事说到底也不算什么大事，就是心里有点堵', 42, 54, 'irritability', {'irritability', 'sadness', 'calm'}),
  HoldoutItem('一觉睡到自然醒，阳光刚好落在被子上', 80, 18, 'restful', {'restful', 'calm', 'contentment'}),
];
