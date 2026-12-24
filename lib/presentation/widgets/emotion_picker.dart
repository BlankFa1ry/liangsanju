import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/local_emotion.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';

/// 一次性情绪录入（V3）：
/// 1. 四个大方向本身可直接点选，点一下即换算出 Russell 二维坐标；
/// 2. 再按需补选更贴近此刻的白话词，坐标随之细化，无需回答额外问题；
/// 3. 「按正文识别」按维度词典 + 修饰语推断大方向、词与坐标。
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

  /// 把抽象坐标翻译成一句人话。
  static String describe(int valence, int arousal) {
    final vText = valence >= 68
        ? '轻快'
        : (valence >= 42 ? '还算平' : '有点沉');
    final aText = arousal >= 66
        ? '有点紧绷'
        : (arousal >= 36 ? '缓急适中' : '比较松弛');
    return '$vText · $aText';
  }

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('最多选 6 个词，先点掉一个再选吧')),
        );
        return;
      }
      next.add(def.key);
    }
    // 不再按词反推大方向：否则列表会突然收窄，其他方向的词「点不到」。
    onEmotionsChanged(next);
    _apply(macroKey, next);
  }

  void _autoDetect(BuildContext context) {
    final text = contentCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('先写几句，再让心光帮你识别吧')),
      );
      return;
    }
    final result = LocalEmotion.assess(
      text,
      moodScore: moodScore,
      seed: 'draft|$text',
    );
    final detected = result.topEmotions.take(3).toSet();
    onMacroChanged(result.macroKey);
    onEmotionsChanged(detected);
    onValenceChanged(result.analysis.valence ?? 50);
    onArousalChanged(result.analysis.arousal ?? 45);
    final cueText = result.cues.take(3).join('、');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '已识别：${EmotionCatalog.labelOf(result.analysis.emotions.first)} · '
          '${describe(result.analysis.valence ?? 50, result.analysis.arousal ?? 45)}'
          '${cueText.isEmpty ? '' : '（线索：$cueText）'}',
        ),
      ),
    );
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
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '此刻更像哪一类？',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    '点一个大方向就完成情绪坐标，再补选贴切的词即可',
                    style: TextStyle(fontSize: 11, color: XgTheme.textSub),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: XgTheme.primary,
                side: const BorderSide(color: XgTheme.primary),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              onPressed: () => _autoDetect(context),
              icon: const Icon(Icons.auto_awesome_outlined, size: 16),
              label: const Text('按正文识别', style: TextStyle(fontSize: 12)),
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
                    : '已选 ${selected.length} 个：'
                        '${selected.map(EmotionCatalog.labelOf).join(' · ')}',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain),
              ),
            ),
            if (selected.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  onEmotionsChanged(const <String>{});
                  _apply(macroKey, const <String>{});
                },
                child: const Text('清空已选', style: TextStyle(fontSize: 11)),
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
                fontSize: 11,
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
              for (final def in EmotionCatalog.inMacro(group.key))
                _EmotionChip(
                  def: def,
                  selected: selected.contains(def.key),
                  onTap: () => _toggleEmotion(context, def),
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
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.insights_outlined,
                  size: 16, color: XgTheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '系统判断：${describe(valence, arousal)}',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: XgTheme.textMain),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      EmotionCatalog.copingLabel(valence, arousal),
                      style: const TextStyle(
                          fontSize: 11, color: XgTheme.textSub),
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
            title: const Text(
              '情绪体系与坐标说明（心理学对应）',
              style: TextStyle(fontSize: 11, color: XgTheme.textSub),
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
                      'Russell 二维：愉悦度 $valence / 100 · 紧绷度 $arousal / 100。'
                      '由上方大方向与具体词一次性换算，无需额外作答。',
                      style: const TextStyle(
                          fontSize: 11, height: 1.6, color: XgTheme.textSub),
                    ),
                    const SizedBox(height: 6),
                    for (final def in selected.map((k) => EmotionCatalog.byKey[k])
                        .whereType<EmotionDef>())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '· ${def.label}：${def.psych}',
                          style: const TextStyle(
                              fontSize: 11, height: 1.5, color: XgTheme.textSub),
                        ),
                      ),
                    if (activeMacro != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '大方向「${activeMacro.label}」：${activeMacro.psych}',
                        style: const TextStyle(
                            fontSize: 11, height: 1.5, color: XgTheme.textSub),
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: XgMotion.duration(context, XgMotion.fast),
        curve: XgMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? def.color.withValues(alpha: 0.16) : XgTheme.surface,
          borderRadius: BorderRadius.circular(14),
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
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? def.color : XgTheme.textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    def.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: XgTheme.textSub),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle, size: 16, color: def.color),
          ],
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: XgMotion.duration(context, XgMotion.fast),
        curve: XgMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? def.color.withValues(alpha: 0.16) : XgTheme.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? def.color : XgTheme.divider,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: selected ? 1.15 : 1.0,
              duration: XgMotion.duration(context, XgMotion.fast),
              curve: XgMotion.standard,
              child: Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                size: 13,
                color: selected ? def.color : XgTheme.textSub,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              def.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? def.color : XgTheme.textMain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
