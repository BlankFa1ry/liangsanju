import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/theme.dart';

/// Plutchik 八类基本情绪 + 日常复合状态多选，附 Russell 二维坐标微调。
class EmotionPicker extends StatelessWidget {
  final Set<String> selected;
  final int valence;
  final int arousal;
  final ValueChanged<Set<String>> onEmotionsChanged;
  final ValueChanged<int> onValenceChanged;
  final ValueChanged<int> onArousalChanged;

  const EmotionPicker({
    super.key,
    required this.selected,
    required this.valence,
    required this.arousal,
    required this.onEmotionsChanged,
    required this.onValenceChanged,
    required this.onArousalChanged,
  });

  void _toggle(String key) {
    final next = Set<String>.from(selected);
    if (next.contains(key)) {
      next.remove(key);
    } else {
      if (next.length >= 3) return; // 最多 3 个
      next.add(key);
    }
    onEmotionsChanged(next);
    // 自动按所选情绪带出二维坐标，用户仍可手动微调
    if (next.isNotEmpty) {
      final v = (next.map((k) => EmotionCatalog.byKey[k]!.valence).reduce((a, b) => a + b) /
              next.length)
          .round();
      final a = (next.map((k) => EmotionCatalog.byKey[k]!.arousal).reduce((a, b) => a + b) /
              next.length)
          .round();
      onValenceChanged(v);
      onArousalChanged(a);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '具体情绪（Plutchik 八类，可多选，最多 3 个）',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: XgTheme.textMain),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: EmotionCatalog.core
              .map((e) => _EmotionChip(
                    def: e,
                    selected: selected.contains(e.key),
                    onTap: () => _toggle(e.key),
                  ))
              .toList(),
        ),
        const SizedBox(height: 16),
        const Text(
          '更贴近日常的状态（选填）',
          style: TextStyle(fontSize: 12, color: XgTheme.textSub),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: EmotionCatalog.all
              .where((e) => !e.isCore)
              .map((e) => _EmotionChip(
                    def: e,
                    selected: selected.contains(e.key),
                    onTap: () => _toggle(e.key),
                  ))
              .toList(),
        ),
        const SizedBox(height: 20),
        const Text(
          '情绪坐标（Russell 二维模型）',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: XgTheme.textMain),
        ),
        const SizedBox(height: 6),
        _AxisSlider(
          label: '效价 Valence',
          hint: valence >= 60 ? '偏愉悦' : (valence <= 40 ? '偏不悦' : '中性'),
          value: valence,
          color: XgTheme.primary,
          onChanged: onValenceChanged,
        ),
        _AxisSlider(
          label: '唤醒 Arousal',
          hint: arousal >= 65 ? '高激活' : (arousal <= 35 ? '低激活/平静' : '适中'),
          value: arousal,
          color: XgTheme.warning,
          onChanged: onArousalChanged,
        ),
      ],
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
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: selected ? Colors.white : def.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(def.label),
        ],
      ),
      selected: selected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        color: selected ? Colors.white : XgTheme.textMain,
      ),
      selectedColor: def.color,
      backgroundColor: XgTheme.surface,
      side: BorderSide(color: selected ? def.color : XgTheme.divider),
      onSelected: (_) => onTap(),
    );
  }
}

class _AxisSlider extends StatelessWidget {
  final String label;
  final String hint;
  final int value;
  final Color color;
  final ValueChanged<int> onChanged;

  const _AxisSlider({
    required this.label,
    required this.hint,
    required this.value,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label,
                style: const TextStyle(fontSize: 12, color: XgTheme.textSub)),
          ),
          Expanded(
            child: Slider(
              value: value.toDouble(),
              min: 0,
              max: 100,
              activeColor: color,
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
          SizedBox(
            width: 68,
            child: Text(
              '$value · $hint',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 11, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
