import 'package:flutter_test/flutter_test.dart';

import 'package:xinguang_app/core/emotion_model.dart';
import 'package:xinguang_app/core/local_emotion.dart';

/// V3 本地情绪引擎真实语料回归：覆盖大方向、程度、否定、转折与危机。
void main() {
  group('本地情绪引擎 · 真实语料大方向校验', () {
    test('高唤醒负向：焦虑与失眠不被误判为平静', () {
      final a = LocalEmotion.assess(
        '今天开会到很晚，特别焦虑，睡不着，心里一直发紧，怕明天汇报搞砸。',
        moodScore: 2,
      );
      expect(a.analysis.emotions, contains('anxiety'));
      expect(a.analysis.valence!, lessThan(42));
      expect(a.analysis.arousal!, greaterThan(65));
      expect(a.cues.any((c) => c.contains('焦虑')), isTrue);
      expect(a.coping, contains('稳住'));

      final b = LocalEmotion.assess(
        '项目截止就在明天，事情太多忙不过来，被催得喘不过气，整个人绷着。',
        moodScore: 2,
      );
      expect(b.analysis.emotions, anyOf(contains('stress'), contains('anxiety')));
      expect(b.analysis.arousal!, greaterThan(60));
      expect(b.analysis.valence!, lessThan(45));
    });

    test('高唤醒正向：释然与开心不被误判为低落', () {
      final a = LocalEmotion.assess(
        '终于把项目交了，松了一大口气，晚上和朋友吃了顿饭，特别开心。',
        moodScore: 5,
      );
      expect(a.analysis.emotions, anyOf(contains('relief'), contains('joy')));
      expect(a.analysis.valence!, greaterThan(65));
      expect(a.cues, contains('松了一大口气'));

      final b = LocalEmotion.assess(
        '没想到居然拿到了这个机会，太好了，有点雀跃，也有点期待。',
        moodScore: 5,
      );
      expect(b.analysis.emotions, contains('anticipation'));
      expect(b.cues, contains('没想到'));
      expect(b.analysis.valence!, greaterThan(60));
      expect(b.analysis.arousal!, greaterThan(55));
    });

    test('低唤醒负向：委屈、疲惫、孤独、失落各自成立', () {
      final wronged = LocalEmotion.assess(
        '明明很努力却还是被否定，心里特别委屈，想哭。',
        moodScore: 2,
      );
      expect(wronged.analysis.emotions, contains('wronged'));
      expect(wronged.analysis.valence!, lessThan(45));

      final tired = LocalEmotion.assess(
        '连着加班三天，熬夜到很晚，累得没力气，只想歇着。',
        moodScore: 2,
      );
      expect(tired.analysis.emotions, contains('fatigue'));
      expect(tired.analysis.arousal!, lessThan(40));

      final lonely = LocalEmotion.assess(
        '一个人待着，没人说话，空落落的，有点想念以前的朋友。',
        moodScore: 2,
      );
      expect(lonely.analysis.emotions, contains('lonely'));
      expect(lonely.analysis.arousal!, lessThan(45));

      final disappointed = LocalEmotion.assess(
        '准备了好久还是没通过，挺失望的，努力像白费了。',
        moodScore: 2,
      );
      expect(disappointed.analysis.emotions, contains('disappointment'));
      expect(disappointed.analysis.valence!, lessThan(45));
    });

    test('愤怒与烦躁：高唤醒负向区分于悲伤', () {
      final angry = LocalEmotion.assess(
        '太气人了，凭什么这样对我，简直不可理喻，想发火。',
        moodScore: 2,
      );
      expect(angry.analysis.emotions, contains('anger'));
      expect(angry.analysis.arousal!, greaterThan(65));
      expect(angry.analysis.valence!, lessThan(40));

      final irritable = LocalEmotion.assess(
        '今天一点小事就烦，没耐心，心浮气躁，可能是太累了。',
        moodScore: 2,
      );
      expect(irritable.analysis.emotions, contains('irritability'));
    });

    test('否定词翻转：不焦虑、不开心、不难过各归其位', () {
      final notAnxious = LocalEmotion.assess('一点也不焦虑，反而挺踏实的。', moodScore: 4);
      expect(notAnxious.analysis.emotions, isNot(contains('anxiety')));
      expect(notAnxious.analysis.valence!, greaterThan(55));
      expect(notAnxious.cues, contains('不焦虑'));

      final notHappy = LocalEmotion.assess('今天一点也不开心。', moodScore: 2);
      expect(notHappy.analysis.emotions, contains('sadness'));
      expect(notHappy.analysis.valence!, lessThan(45));

      final notSad = LocalEmotion.assess('其实没那么难过了，慢慢缓过来了。', moodScore: 4);
      expect(notSad.analysis.emotions, isNot(contains('sadness')));
    });

    test('转折与时间对比：现在的状态压过过去', () {
      final contrast = LocalEmotion.assess(
        '以前总焦虑睡不着，但现在慢慢平静下来了，也踏实了。',
        moodScore: 4,
      );
      expect(contrast.analysis.emotions,
          anyOf(contains('calm'), contains('trust'), contains('relief')));
      expect(contrast.analysis.valence!, greaterThan(55));
      expect(contrast.analysis.arousal!, lessThan(55));
    });

    test('程度副词放大：特别 vs 有点', () {
      const base = '今天有点累，慢慢来吧。';
      const strong = '今天特别累，精疲力尽，撑不住了。';
      final weak = LocalEmotion.assess(base, moodScore: 3);
      final heavy = LocalEmotion.assess(strong, moodScore: 3);
      expect(heavy.analysis.intensity, greaterThan(weak.analysis.intensity));
      expect(heavy.analysis.valence!, lessThan(weak.analysis.valence!));
    });

    test('中性文本仍以自评分为先验，但两种极端不会同落平静', () {
      const text = '下午去楼下走了走，买了杯咖啡。';
      final low = LocalEmotion.assess(text, moodScore: 1);
      final high = LocalEmotion.assess(text, moodScore: 5);
      expect(low.analysis.emotionLabel, '难过');
      expect(high.analysis.emotionLabel, '开心');
      expect(high.analysis.valence! - low.analysis.valence!, greaterThan(50));
    });

    test('危机信号优先并输出支持提示', () {
      final r = LocalEmotion.assess('最近真的不想活了，太累了', moodScore: 1);
      expect(r.analysis.riskFlag, 1);
      expect(r.analysis.emotions, ['need_support']);
      expect(r.analysis.suggestionText, contains('心理援助热线'));
    });

    test('25 个情绪词均有心理学对应与差异化文案', () {
      expect(LocalEmotion.assess('', moodScore: 3).analysis.emotionLabel, isNotEmpty);
      expect(LocalEmotion.assess('', moodScore: 3).coping, isNotEmpty);
      final empathySet = <String>{};
      for (var i = 0; i < 8; i++) {
        empathySet.add(
          LocalEmotion.estimate('有点难过', 'diary-$i', moodScore: 2).empathyText,
        );
      }
      expect(empathySet.length, greaterThan(1));
    });

    test('分类体系完整覆盖 Plutchik 八类与 Russell 四象限', () {
      expect(EmotionCatalog.core.length, 8);
      expect(EmotionCatalog.all.length, 25);
      expect(EmotionCatalog.macros.length, 4);
      for (final def in EmotionCatalog.all) {
        expect(def.psych, isNotEmpty);
        expect(def.coping, isIn(['savor', 'sustain', 'activate', 'regulate']));
        expect(EmotionCatalog.macroByKey.containsKey(def.macro), isTrue);
        expect(EmotionCatalog.scripts.containsKey(def.key), isTrue);
      }
      // 旧版本已保存的 16 个 key 必须全部兼容，避免历史日记失效。
      const legacy = [
        'joy', 'trust', 'anticipation', 'surprise', 'sadness', 'disgust',
        'anger', 'fear', 'calm', 'fatigue', 'anxiety', 'wronged', 'relief',
        'gratitude', 'lonely', 'guilt',
      ];
      for (final key in legacy) {
        expect(EmotionCatalog.byKey.containsKey(key), isTrue, reason: key);
      }
    });
  });
}
