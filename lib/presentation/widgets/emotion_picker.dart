import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/emotion_scale.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import 'xg_reactive.dart';

import 'xg_toast.dart';
/// 一次性情绪录入（V3）：
/// 1. 四个大方向本身可直接点选，点一下即换算出 Russell 二维坐标；
/// 2. 再按需补选更贴近此刻的白话词，坐标随之细化，无需回答额外问题；
/// 3. 「按正文识别」已上移到日记框正下方的第一个操作（见 DetectEmotionBar），
///    这里只负责选择与换算，避免同一页出现两个识别入口。
class EmotionPicker extends StatelessWidget {
  final TextEditingController contentCtrl;
  final int moodScore;
  final String? macroKey;
  final Set<String> selected;
  final int valence;
  final int arousal;
  final ValueChanged<String?> onMacroChanged;
  final ValueChanged<Set<String>> onEmotionsChanged;
  final ValueChanged<int> onValenceChanged;
  final ValueChanged<int> onArousalChanged;
  /// V3.8：区分「引擎自动识别填入」与「用户手动点选」，避免文案误导。
  final bool autoDetected;

  const EmotionPicker({
    super.key,
    required this.contentCtrl,
    required this.moodScore,
    required this.macroKey,
    required this.selected,
    required this.valence,
    required this.arousal,
    required this.onMacroChanged,
    required this.onEmotionsChanged,
    required this.onValenceChanged,
    required this.onArousalChanged,
    this.autoDetected = false,
  });

  /// 纯函数：由大方向与具体词一次性换算 Russell 坐标，无需用户再回答任何问题。
  static (int valence, int arousal) deriveCoordinates({
    String? macroKey,
    Set<String> emotions = const {},
    int? moodScore,
  }) {
    final macro = macroKey == null ? null : EmotionCatalog.macroByKey[macroKey];
    final valid = emotions.where(EmotionCatalog.byKey.containsKey).toList();
    if (valid.isNotEmpty) {
      final ev = valid.map((k) => EmotionCatalog.byKey[k]!.valence).reduce((a, b) => a + b) /
          valid.length;
      final ea = valid.map((k) => EmotionCatalog.byKey[k]!.arousal).reduce((a, b) => a + b) /
          valid.length;
      if (macro != null) {
        return (
          (ev * 0.8 + macro.valence * 0.2).round().clamp(0, 100),
          (ea * 0.8 + macro.arousal * 0.2).round().clamp(0, 100),
        );
      }
      return (ev.round().clamp(0, 100), ea.round().clamp(0, 100));
    }
    if (macro != null) return (macro.valence, macro.arousal);
    return (
      EmotionCatalog.valenceFromMood(moodScore ?? 3),
      45,
    );
  }

  /// 把抽象坐标翻译成一句人话；V3.8 统一委托 EmotionScale，
  /// 高唤醒正效价不再误写成「有点紧绷」。
  static String describe(int valence, int arousal) =>
      EmotionScale.describe(valence, arousal);

  void _apply(String? nextMacro, Set<String> nextEmotions) {
    final coords = deriveCoordinates(
      macroKey: nextMacro,
      emotions: nextEmotions,
      moodScore: moodScore,
    );
    onValenceChanged(coords.$1);
    onArousalChanged(coords.$2);
  }

  void _selectMacro(BuildContext context, String key) {
    final nextMacro = macroKey == key ? null : key;
    // 切换大方向时保留已选词，避免用户已挑好的感受突然消失；
    // 坐标由「大方向 + 具体词」加权融合，允许跨组表达复杂情绪。
    onMacroChanged(nextMacro);
    _apply(nextMacro, selected);
  }

  void _toggleEmotion(BuildContext context, EmotionDef def) {
    final next = Set<String>.from(selected);
    if (next.contains(def.key)) {
      next.remove(def.key);
    } else {
      if (next.length >= 6) {
        showXgToast(context, '最多选 6 个词，先点掉一个再选吧', error: true);
        return;
      }
      next.add(def.key);
    }
    // 不再按词反推大方向：否则列表会突然收窄，其他方向的词「点不到」。
    onEmotionsChanged(next);
    _apply(macroKey, next);
  }

  @override
  Widget build(BuildContext context) {
    final activeMacro = macroKey == null ? null : EmotionCatalog.macroByKey[macroKey];
    // 当前大方向排在最前，但其余方向的词依然全部可见、可点选，避免「跳过去就选不到」。
    final orderedMacros = activeMacro == null
        ? EmotionCatalog.macros
        : [
            activeMacro,
            ...EmotionCatalog.macros.where((m) => m.key != activeMacro.key),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '此刻更像哪一类？',
              style: TextStyle(
                  fontSize: XgTheme.fontBody,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain),
            ),
            SizedBox(height: 2),
            Text(
              '点一个大方向就完成情绪坐标，再补选贴切的词即可',
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 2×2 大方向卡片：本身可选，点一下即生成坐标。
        for (var row = 0; row < 2; row++) ...[
          Row(
            children: [
              Expanded(
                child: _MacroTile(
                  def: EmotionCatalog.macros[row * 2],
                  selected: macroKey == EmotionCatalog.macros[row * 2].key,
                  onTap: () =>
                      _selectMacro(context, EmotionCatalog.macros[row * 2].key),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroTile(
                  def: EmotionCatalog.macros[row * 2 + 1],
                  selected: macroKey == EmotionCatalog.macros[row * 2 + 1].key,
                  onTap: () => _selectMacro(
                      context, EmotionCatalog.macros[row * 2 + 1].key),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                selected.isEmpty
                    ? (activeMacro == null
                        ? '也可以直接挑具体的感受（最多 6 个，可跨类多选）'
                        : '${activeMacro.label} · 再挑更贴切的词（可不选，最多 6 个）')
                    : '${autoDetected ? '识别到' : '已选'} ${selected.length} 个'
                        '${autoDetected ? '（自动）' : ''}：'
                        '${selected.map(EmotionCatalog.labelOf).join(' · ')}',
                style: TextStyle(
                    fontSize: XgTheme.fontBody,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain),
              ),
            ),
            if (selected.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () {
                  onEmotionsChanged(const <String>{});
                  _apply(macroKey, const <String>{});
                },
                child: const Text('清空已选', style: TextStyle(fontSize: XgTheme.fontLabel)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final group in orderedMacros) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6, top: 4),
            child: Text(
              '${group.label} · ${group.subtitle}'
              '${activeMacro?.key == group.key ? '（当前方向）' : ''}',
              style: TextStyle(
                fontSize: XgTheme.fontLabel,
                color: activeMacro?.key == group.key
                    ? group.color
                    : XgTheme.textSub,
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < EmotionCatalog.inMacro(group.key).length; i++)
                XgPopIn(
                  key: ValueKey<String>(
                      'emotion-${EmotionCatalog.inMacro(group.key)[i].key}'),
                  index: orderedMacros.indexOf(group) * 4 + i,
                  child: _EmotionChip(
                    def: EmotionCatalog.inMacro(group.key)[i],
                    selected: selected.contains(
                        EmotionCatalog.inMacro(group.key)[i].key),
                    onTap: () =>
                        _toggleEmotion(context, EmotionCatalog.inMacro(group.key)[i]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: XgTheme.primarySoft,
            borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
          ),
          child: Row(
            children: [
              Icon(Icons.insights_outlined,
                  size: 16, color: XgTheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '系统判断：${describe(valence, arousal)}',
                      style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          fontWeight: FontWeight.w500,
                          color: XgTheme.textMain),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      EmotionCatalog.copingLabel(valence, arousal),
                      style: TextStyle(
                          fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            title: Text(
              '情绪体系与坐标说明（心理学对应）',
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
            ),
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '愉悦度 $valence / 100 · 身体节奏 $arousal / 100。'
                      '由上方大方向与具体词一次性换算，无需额外作答。',
                      style: TextStyle(
                          fontSize: XgTheme.fontLabel, height: 1.6, color: XgTheme.textSub),
                    ),
                    const SizedBox(height: 6),
                    for (final def in selected.map((k) => EmotionCatalog.byKey[k])
                        .whereType<EmotionDef>())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '· ${def.label}：${def.psych}',
                          style: TextStyle(
                              fontSize: XgTheme.fontLabel, height: 1.5, color: XgTheme.textSub),
                        ),
                      ),
                    if (activeMacro != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '大方向「${activeMacro.label}」：${activeMacro.psych}',
                        style: TextStyle(
                            fontSize: XgTheme.fontLabel, height: 1.5, color: XgTheme.textSub),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MacroTile extends StatelessWidget {
  final MacroDef def;
  final bool selected;
  final VoidCallback onTap;

  const _MacroTile({
    required this.def,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${def.label}方向，${selected ? '已选' : '未选'}',
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          constraints: const BoxConstraints(minHeight: 48),
        duration: XgMotion.duration(context, XgMotion.fast),
        curve: XgMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? def.color.withValues(alpha: 0.16) : XgTheme.surface,
          borderRadius: BorderRadius.circular(XgTheme.radiusButton),
          border: Border.all(
            color: selected ? def.color : XgTheme.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: def.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    def.label,
                    style: TextStyle(
                      fontSize: XgTheme.fontBody,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? def.color : XgTheme.textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    def.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.textSub),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle, size: 16, color: def.color),
          ],
        ),
      ),
      ),
    );
  }
}

class _EmotionChip extends StatelessWidget {
  final EmotionDef def;
  final bool selected;
  final VoidCallback onTap;

  const _EmotionChip({
    required this.def,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // V3.1.1：不再依赖 material_ui 的 ChoiceChip 选中态回调，改为与主卡片一致的自绘 chip，
    // 避免部分机型上「点不动 / 某一项始终高亮」的第三方组件状态同步问题。
    return Semantics(
      label: '${def.label}，${selected ? '已选' : '未选'}',
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          duration: XgMotion.duration(context, XgMotion.fast),
        curve: XgMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? def.color.withValues(alpha: 0.16) : XgTheme.surface,
          borderRadius: BorderRadius.circular(XgTheme.radiusPill),
          border: Border.all(
            color: selected ? def.color : XgTheme.divider,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: XgRippleBurst(
                trigger: selected ? 1 : 0,
                color: def.color,
                dimension: 26,
                child: Center(
                  child: AnimatedScale(
                    scale: selected ? 1.08 : 1.0,
                    duration: XgMotion.duration(context, XgMotion.fast),
                    curve: XgMotion.popCurve,
                    child: Icon(
                      selected ? Icons.star_rounded : Icons.circle_outlined,
                      size: 14,
                      color: selected ? def.color : XgTheme.textSub,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 3),
            Text(
              def.label,
              style: TextStyle(
                fontSize: XgTheme.fontBody,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? def.color : XgTheme.textMain,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
