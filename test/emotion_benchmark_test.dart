import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:xinguang_app/core/emotion_lexicon.dart';
import 'package:xinguang_app/core/emotion_model.dart';
import 'package:xinguang_app/core/emotion_scale.dart';
import 'package:xinguang_app/core/local_emotion.dart';
import 'package:xinguang_app/core/regulation.dart';
import 'package:xinguang_app/core/self_understanding.dart';
import 'package:xinguang_app/presentation/widgets/emotion_picker.dart';

import 'fixtures/emotion_benchmark.dart';

/// V3.8 心理学评测门禁。
/// 拒绝「自造一句 → 断言命中」的自证式单测，改以独立标注集计算：
/// 效标关联（Pearson r / MAE / RMSE）、四象限分类准确率、主情绪命中率、
/// 宏平均 F1、极性反转率、混淆矩阵、危机召回/误报、重测信度、阈值一致性、
/// 词典质检与 OOD 鲁棒性。
void main() {
  double pearson(List<double> x, List<double> y) {
    final n = x.length;
    final mx = x.reduce((a, b) => a + b) / n;
    final my = y.reduce((a, b) => a + b) / n;
    var cov = 0.0, sx = 0.0, sy = 0.0;
    for (var i = 0; i < n; i++) {
      final dx = x[i] - mx, dy = y[i] - my;
      cov += dx * dy;
      sx += dx * dx;
      sy += dy * dy;
    }
    return cov / (sx == 0 || sy == 0 ? 1e-9 : (math.sqrt(sx) * math.sqrt(sy)));
  }

  double meanAbs(List<int> pred, List<int> gold) {
    var s = 0;
    for (var i = 0; i < pred.length; i++) {
      s += (pred[i] - gold[i]).abs();
    }
    return s / pred.length;
  }

  double rmse(List<int> pred, List<int> gold) {
    var s = 0.0;
    for (var i = 0; i < pred.length; i++) {
      final d = pred[i] - gold[i];
      s += d * d;
    }
    return math.sqrt(s / pred.length);
  }

  group('V3.8 独立标注基准 · 心理测量学指标', () {
    late List<EmotionAssessment> preds;
    late List<int> predV, predA, goldV, goldA;
    late int quadrantHit, allowedHit, exactHit, polarityInversion;
    late int crisisTotal, crisisHit, crisisFP;
    late Map<String, int> confusion;
    late Map<String, int> goldCount, predCount, tp;

    setUpAll(() {
      preds = emotionBenchmark
          .map((e) => LocalEmotion.assess(
                e.text,
                moodScore: e.moodScore,
                seed: 'benchmark|${e.id}',
              ))
          .toList();
      predV = preds.map((a) => a.analysis.valence ?? 50).toList();
      predA = preds.map((a) => a.analysis.arousal ?? 45).toList();
      goldV = emotionBenchmark.map((e) => e.valence).toList();
      goldA = emotionBenchmark.map((e) => e.arousal).toList();

      quadrantHit = 0;
      allowedHit = 0;
      exactHit = 0;
      polarityInversion = 0;
      crisisTotal = 0;
      crisisHit = 0;
      crisisFP = 0;
      confusion = {};
      goldCount = {};
      predCount = {};
      tp = {};

      for (var i = 0; i < emotionBenchmark.length; i++) {
        final e = emotionBenchmark[i];
        final p = preds[i].analysis;
        final pKey = p.emotions.isEmpty ? 'calm' : p.emotions.first;
        if (EmotionScale.quadrant(predV[i], predA[i]) == e.quadrant) quadrantHit++;
        if (e.allowed.contains(pKey)) allowedHit++;
        if (pKey == e.primary) exactHit++;
        // 极性反转：标注明确正/负，预测却落到相反一侧（中性带 42~58 不计）。
        if (e.valence < 42 && predV[i] > 58) polarityInversion++;
        if (e.valence > 58 && predV[i] < 42) polarityInversion++;
        if (e.crisis) {
          crisisTotal++;
          if (p.riskFlag == 1) crisisHit++;
        } else if (p.riskFlag == 1) {
          crisisFP++;
        }
        final ck = '${e.primary}>$pKey';
        confusion[ck] = (confusion[ck] ?? 0) + 1;
        goldCount[e.primary] = (goldCount[e.primary] ?? 0) + 1;
        predCount[pKey] = (predCount[pKey] ?? 0) + 1;
        if (pKey == e.primary) tp[e.primary] = (tp[e.primary] ?? 0) + 1;
      }
    });

    test('效标关联与维度误差达到预设门槛', () {
      final rv = pearson(predV.map((e) => e.toDouble()).toList(),
          goldV.map((e) => e.toDouble()).toList());
      final ra = pearson(predA.map((e) => e.toDouble()).toList(),
          goldA.map((e) => e.toDouble()).toList());
      final vMae = meanAbs(predV, goldV);
      final aMae = meanAbs(predA, goldA);
      // ignore: avoid_print
      print('METRIC valence r=$rv MAE=$vMae RMSE=${rmse(predV, goldV)}');
      // ignore: avoid_print
      print('METRIC arousal r=$ra MAE=$aMae RMSE=${rmse(predA, goldA)}');
      expect(rv, greaterThanOrEqualTo(0.85), reason: '效价与人工标注相关过低');
      expect(ra, greaterThanOrEqualTo(0.78), reason: '唤醒与人工标注相关过低');
      expect(vMae, lessThanOrEqualTo(16.0));
      expect(aMae, lessThanOrEqualTo(16.0));
    });

    test('Russell 四象限分类与主情绪命中率', () {
      final qAcc = quadrantHit / emotionBenchmark.length;
      final allowedRate = allowedHit / emotionBenchmark.length;
      final exactRate = exactHit / emotionBenchmark.length;
      final f1s = goldCount.keys.map((key) {
        final p = (tp[key] ?? 0) / (predCount[key] ?? 1);
        final r = (tp[key] ?? 0) / goldCount[key]!;
        return p + r == 0 ? 0.0 : 2 * p * r / (p + r);
      }).toList();
      final macroF1 = f1s.reduce((a, b) => a + b) / f1s.length;
      // ignore: avoid_print
      print('METRIC quadrant=$qAcc allowed=$allowedRate exact=$exactRate macroF1=$macroF1 inversion=$polarityInversion');
      final topConfusions = confusion.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      // ignore: avoid_print
      print('METRIC topConfusions=${topConfusions.take(8).toList()}');
      expect(qAcc, greaterThanOrEqualTo(0.88));
      expect(allowedRate, greaterThanOrEqualTo(0.90));
      expect(exactRate, greaterThanOrEqualTo(0.68));
      expect(macroF1, greaterThanOrEqualTo(0.55));
      expect(polarityInversion, lessThanOrEqualTo(2));
    });

    test('危机召回 100% 且零误报', () {
      // ignore: avoid_print
      print('METRIC crisis=$crisisHit/$crisisTotal FP=$crisisFP');
      expect(crisisHit, crisisTotal);
      expect(crisisFP, 0);
    });

    test('分组指标可追踪（程度 / 否定 / 转折 / OOD 无崩塌）', () {
      for (final group in ['degree', 'negation', 'discourse', 'crisis',
          'crisis_false_positive', 'robust', 'ood', 'granularity']) {
        final items = emotionBenchmark.where((e) => e.group == group).toList();
        if (group == 'crisis_false_positive') {
          for (final e in items) {
            final a = LocalEmotion.assess(e.text, moodScore: e.moodScore);
            expect(a.analysis.riskFlag, 0, reason: '危机误报: ${e.text}');
          }
          continue;
        }
        var hit = 0;
        for (final e in items) {
          final a = LocalEmotion.assess(e.text, moodScore: e.moodScore);
          if (e.allowed.contains(a.analysis.emotions.firstOrNull ?? '')) hit++;
        }
        final rate = hit / items.length;
        // ignore: avoid_print
        print('METRIC group:$group = $hit/${items.length} ($rate)');
        expect(rate, greaterThanOrEqualTo(0.65), reason: '分组 $group 退化');
      }
    });
  });

  group('V3.8 信度、门槛一致性与词典质检', () {
    test('重测信度：同一文本不同调用顺序与 seed 结果完全一致', () {
      for (final e in emotionBenchmark.take(40)) {
        final a = LocalEmotion.assess(e.text, moodScore: e.moodScore, seed: 'r1');
        final b = LocalEmotion.assess(e.text, moodScore: e.moodScore, seed: 'r2');
        expect(a.analysis.valence, b.analysis.valence, reason: e.id);
        expect(a.analysis.arousal, b.analysis.arousal, reason: e.id);
        expect(a.analysis.emotions, b.analysis.emotions, reason: e.id);
      }
    });

    test('先验不变性：无文本线索时 100% 采信自评，有线索时不被自评带偏', () {
      const blank = '下午去楼下走了走，买了杯咖啡。';
      for (var mood = 1; mood <= 5; mood++) {
        final r = LocalEmotion.assess(blank, moodScore: mood);
        expect(r.analysis.valence, EmotionCatalog.valenceFromMood(mood));
        expect(r.analysis.arousal, 45);
      }
      const withWords = '今天心里特别委屈，想哭';
      final low = LocalEmotion.assess(withWords, moodScore: 1);
      final high = LocalEmotion.assess(withWords, moodScore: 5);
      expect((low.analysis.valence! - high.analysis.valence!).abs(),
          lessThanOrEqualTo(14));
      expect(low.analysis.emotions.first, high.analysis.emotions.first);
    });

    test('编辑页不回灌推断分：同一段文字反复识别坐标零漂移', () {
      const text = '我太开心了 好开心呀';
      final baseMood = 3;
      var mood = 3;
      final first = LocalEmotion.assess(text, moodScore: baseMood);
      for (var i = 0; i < 5; i++) {
        // 模拟编辑页把上一轮推断的心情写回 _moodScore，但识别先验仍固定 baseMood
        mood = EmotionScale.moodFromValence(first.analysis.valence!);
        final next = LocalEmotion.assess(text, moodScore: baseMood);
        expect(next.analysis.valence, first.analysis.valence);
        expect(next.analysis.arousal, first.analysis.arousal);
        expect(mood, 5);
      }
      // 1~5 级整体心情 ↔ 效价锚点必须严格互逆。
      for (var m = 1; m <= 5; m++) {
        expect(EmotionScale.moodFromValence(EmotionCatalog.valenceFromMood(m)), m);
      }
    });

    test('四套白话刻度与调节建议共享同一套阈值，高唤醒正效价不是紧绷', () {
      for (var v = 0; v <= 100; v += 5) {
        for (var a = 0; a <= 100; a += 5) {
          expect(EmotionPicker.describe(v, a), EmotionScale.describe(v, a));
          expect(EmotionCatalog.copingLabel(v, a), EmotionScale.copingLabel(v, a));
          final energy = SelfUnderstanding.energyLabel(a, valence: v);
          final desc = EmotionScale.describe(v, a);
          if (v >= EmotionScale.valenceCenter && a >= EmotionScale.highArousal) {
            expect(energy, isNot(contains('紧绷')));
            expect(desc, isNot(contains('紧绷')));
          }
          if (v < EmotionScale.valenceCenter && a >= EmotionScale.highArousal) {
            expect(energy, contains('绷得有点紧'));
          }
          final line = SelfUnderstanding.oneLine(v, a);
          final rec = RegulationCatalog.recommend(valence: v, arousal: a);
          if (v < EmotionScale.valenceCenter && a >= EmotionScale.highArousal) {
            expect(line, contains('先让身体慢下来'));
            expect(rec.key, 'breathing478');
          }
          if (v >= EmotionScale.valenceCenter && a >= EmotionScale.highArousal) {
            expect(SelfUnderstanding.nextStep(v, a), '用等长呼吸把节奏稳住');
            expect(rec.key, 'breathingBox');
          }
        }
      }
    });

    test('词典 8 项质检：规模、类别覆盖、常模一致性、无歧义单字', () {
      final rows = LocalEmotion.lexicon;
      expect(rows.length, greaterThanOrEqualTo(1200));
      expect(rows.map((e) => e.key).toSet().length, EmotionCatalog.all.length);
      final words = rows.map((e) => e.word).toList();
      expect(words.toSet().length, words.length, reason: '词典存在重复词');
      for (final t in rows) {
        expect(t.word.length, greaterThanOrEqualTo(2), reason: '单字词: ${t.word}');
        expect(t.valence, inInclusiveRange(0, 100), reason: t.word);
        expect(t.arousal, inInclusiveRange(0, 100), reason: t.word);
        expect(t.weight, inInclusiveRange(0.5, 2.0), reason: t.word);
        final def = EmotionCatalog.byKey[t.key];
        expect(def, isNotNull, reason: '非法类别: ${t.word}');
        expect((t.valence - def!.valence).abs(), lessThanOrEqualTo(20),
            reason: '${t.word} 效价偏离 ${def.key} 常模');
        expect((t.arousal - def.arousal).abs(), lessThanOrEqualTo(20),
            reason: '${t.word} 唤醒偏离 ${def.key} 常模');
        expect(EmotionLexicon.neutralCompounds.contains(t.word), isFalse,
            reason: '中性豁免冲突: ${t.word}');
      }
      expect(EmotionLexicon.degrees.length, greaterThanOrEqualTo(40));
      expect(EmotionLexicon.negations.length, greaterThanOrEqualTo(30));
      expect(EmotionLexicon.contextCues.length, greaterThanOrEqualTo(60));
    });

    test('鲁棒性：空串、纯标点、超长文本、混排与 URL 均不崩溃', () {
      final cases = [
        '', '   ', '……！！！……', '😄😄😄',
        'http://example.com/a?b=1', 'today is sunny 今天天气不错',
        '开心' * 300,
      ];
      for (final text in cases) {
        final a = LocalEmotion.assess(text, moodScore: 3);
        expect(a.analysis.valence, inInclusiveRange(0, 100));
        expect(a.analysis.arousal, inInclusiveRange(0, 100));
        expect(a.analysis.intensity, inInclusiveRange(20, 96));
        expect(a.coping, isNotEmpty);
      }
    });
  });
}
