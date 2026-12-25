import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:xinguang_app/core/emotion_scale.dart';
import 'package:xinguang_app/core/local_emotion.dart';

import 'fixtures/emotion_holdout.dart';

/// V3.8 留出集泛化门禁：语句在词典与规则定稿后才撰写，不参与任何调参。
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
    return cov / (sx == 0 || sy == 0 ? 1e-9 : math.sqrt(sx) * math.sqrt(sy));
  }

  test('留出集：维度相关、四象限与主情绪泛化水平', () {
    final preds = emotionHoldout.map((e) => LocalEmotion.assess(e.text)).toList();
    final pv = preds.map((a) => a.analysis.valence ?? 50).toList();
    final pa = preds.map((a) => a.analysis.arousal ?? 45).toList();
    final gv = emotionHoldout.map((e) => e.valence).toList();
    final ga = emotionHoldout.map((e) => e.arousal).toList();

    var qHit = 0, allowedHit = 0, inversion = 0, crisisHit = 0, crisisFP = 0;
    for (var i = 0; i < emotionHoldout.length; i++) {
      final e = emotionHoldout[i];
      final p = preds[i].analysis;
      final key = p.emotions.isEmpty ? 'calm' : p.emotions.first;
      if (EmotionScale.quadrant(pv[i], pa[i]) == e.quadrant) qHit++;
      if (e.allowed.contains(key)) allowedHit++;
      if (e.valence < 42 && pv[i] > 58) inversion++;
      if (e.valence > 58 && pv[i] < 42) inversion++;
      if (e.crisis) {
        if (p.riskFlag == 1) crisisHit++;
      } else if (p.riskFlag == 1) {
        crisisFP++;
      }
    }
    final rv = pearson(pv.map((e) => e.toDouble()).toList(), gv.map((e) => e.toDouble()).toList());
    final ra = pearson(pa.map((e) => e.toDouble()).toList(), ga.map((e) => e.toDouble()).toList());
    var maeSum = 0, aMaeSum = 0;
    for (var i = 0; i < pv.length; i++) {
      maeSum += (pv[i] - gv[i]).abs();
      aMaeSum += (pa[i] - ga[i]).abs();
    }
    final vMae = maeSum / pv.length;
    final aMae = aMaeSum / pa.length;
    // ignore: avoid_print
    print('HOLDOUT n=${emotionHoldout.length} valence r=$rv arousal r=$ra vMAE=$vMae aMAE=$aMae quadrant=${qHit / emotionHoldout.length} allowed=${allowedHit / emotionHoldout.length} inversion=$inversion crisis=$crisisHit FP=$crisisFP');
    // 留出集门槛刻意低于内部基准，反映真实泛化落差，不为过拟合而调词。
    expect(rv, greaterThanOrEqualTo(0.72));
    expect(ra, greaterThanOrEqualTo(0.68));
    expect(qHit / emotionHoldout.length, greaterThanOrEqualTo(0.80));
    expect(allowedHit / emotionHoldout.length, greaterThanOrEqualTo(0.75));
    expect(inversion, lessThanOrEqualTo(2));
    expect(crisisHit, 1);
    expect(crisisFP, 0);
    expect(vMae, lessThan(20));
  });
}
