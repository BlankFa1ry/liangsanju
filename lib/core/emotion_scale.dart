/// V3.8 统一情绪刻度与四象限白话转译。
///
/// 心理学依据：Russell(1980) Circumplex 以「效价 Valence（舒不舒服）×
/// 唤醒 Arousal（身体激活度）」两个正交轴刻画核心情感。
/// 关键校正：**唤醒 ≠ 紧张**。高唤醒 + 正效价是「兴奋 / 亮起来 / 节奏偏快」，
/// 只有高唤醒 + 负效价才是「紧绷 / 焦虑」。V3.7 及之前把 arousal ≥ 66
/// 一律翻译成「有点紧绷」，导致「我太开心了」被说成紧绷，属于概念混淆。
///
/// 全应用（编辑页识别条、解读卡、洞察一句话、急救推荐、应对标签）
/// 共用本文件的同一组阈值，杜绝 55 / 60 / 62 / 66 多套刻度打架。
class EmotionScale {
  EmotionScale._();

  /// Russell 两轴中轴（象限分界）。
  static const int valenceCenter = 50;
  static const int arousalNeutral = 45;

  /// 行为与调节阈值：高于此值视为「高激活」，与 RegulationCatalog 一致。
  static const int highArousal = 60;

  /// 低激活阈值。
  static const int lowArousal = 38;

  /// 白话「心里」三档刻度。
  static const int comfortLow = 38;
  static const int comfortHigh = 62;

  /// Russell 效价(0~100) → 编辑页 1~5 级整体心情，严格为
  /// EmotionCatalog.valenceFromMood(10/30/50/70/90 ↔ 1/2/3/4/5) 的逆函数。
  /// V3.8 修复：旧式 `((v - 10) / 20).round()` 漏加 1，导致 V=90 仍显示 4 级。
  static int moodFromValence(int valence) =>
      (((valence - 10) / 20) + 1).round().clamp(1, 5);

  /// Russell 四象限：brightActive / brightCalm / tense / heavyLow。
  static String quadrant(int valence, int arousal) {
    if (valence >= valenceCenter && arousal >= highArousal) return 'brightActive';
    if (valence >= valenceCenter) return 'brightCalm';
    if (arousal >= highArousal) return 'tense';
    return 'heavyLow';
  }

  /// 「心里舒不舒服」白话，只由效价决定。
  static String comfortWord(int valence) {
    if (valence < comfortLow) return '心里不太舒服';
    if (valence < comfortHigh) return '说不上舒服不舒服';
    return '心里挺舒服';
  }

  /// 「身体有没有力气 / 节奏」白话，必须与效价联合判断：
  /// 高唤醒正效价 = 亮起来、节奏偏快；高唤醒负效价 = 绷得紧。
  static String energyWord(int valence, int arousal) {
    final positive = valence >= valenceCenter;
    if (arousal >= highArousal) {
      return positive ? '亮起来、节奏偏快' : '身体绷得有点紧';
    }
    if (arousal < lowArousal) {
      return positive ? '比较松弛' : '没什么力气';
    }
    return positive ? '缓急适中' : '节奏还算平稳';
  }

  /// 编辑页识别条的极简两维度白话（与 energyWord 同源，不另立阈值）。
  static String describe(int valence, int arousal) {
    final v = valence >= comfortHigh
        ? '轻快'
        : (valence >= comfortLow ? '还算平' : '有点沉');
    return '$v · ${energyWord(valence, arousal)}';
  }

  /// Lazarus 认知评价 × Gross 调节模型的四象限应对方向。
  static String copingLabel(int valence, int arousal) {
    switch (quadrant(valence, arousal)) {
      case 'tense':
        return '先稳住身体，再拆开问题';
      case 'heavyLow':
        return '先补能量，温柔地行为激活';
      case 'brightActive':
        return '留住这份亮色，慢慢品味';
      default:
        return '守住这份安稳，不必打扰它';
    }
  }
}
