import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/local_emotion.dart';
import '../../core/theme.dart';

/// 直觉情绪分组：全部使用日常白话，后台仍映射 Plutchik / 日常复合情绪 key。
class _EmotionGroup {
  final String title;
  final String subtitle;
  final List<String> keys;

  const _EmotionGroup(this.title, this.subtitle, this.keys);
}

const List<_EmotionGroup> _groups = [
  _EmotionGroup('轻快一点', '心里亮起来的部分', [
    'joy', 'trust', 'anticipation', 'surprise', 'relief', 'gratitude',
  ]),
  _EmotionGroup('有点沉', '需要被好好看见的部分', [
    'sadness', 'wronged', 'lonely', 'guilt',
  ]),
  _EmotionGroup('绷着 / 不舒服', '身体或心里在发紧', [
    'anxiety', 'anger', 'fear', 'disgust',
  ]),
  _EmotionGroup('慢下来', '安静或没电了', [
    'calm', 'fatigue',
  ]),
];

/// 直白问题选项：(白话文案, 分值)。
const List<(String label, int value)> _feelingOptions = [
  ('很高兴', 90), ('还不错', 70), ('有点闷', 35), ('很难过', 15),
];
const List<(String label, int value)> _tensionOptions = [
  ('很松弛', 15), ('还算平', 38), ('有点绷', 65), ('绷得厉害', 88),
];
const List<(String label, int value)> _energyOptions = [
  ('满格', 78), ('尚可', 52), ('偏低', 30), ('见底', 15),
];

/// 情绪录入区（V2.1 改造）：
/// 从「直白内容 / 日常选择」出发，自动换算出统计雷达所需的抽象二维坐标。
class EmotionPicker extends StatelessWidget {
  final TextEditingController contentCtrl;
  final int moodScore;
  final Set<String> selected;
  final int valence;
  final int arousal;
  final ValueChanged<Set<String>> onEmotionsChanged;
  final ValueChanged<int> onValenceChanged;
  final ValueChanged<int> onArousalChanged;

  /// 直白问题的当前选择（null 表示未作答）。
  final int? feeling;
  final int? tension;
  final int? energy;
  final ValueChanged<int?> onFeelingChanged;
  final ValueChanged<int?> onTensionChanged;
  final ValueChanged<int?> onEnergyChanged;

  const EmotionPicker({
    super.key,
    required this.contentCtrl,
    required this.moodScore,
    required this.selected,
    required this.valence,
    required this.arousal,
    required this.onEmotionsChanged,
    required this.onValenceChanged,
    required this.onArousalChanged,
    required this.feeling,
    required this.tension,
    required this.energy,
    required this.onFeelingChanged,
    required this.onTensionChanged,
    required this.onEnergyChanged,
  });

  /// 由白话选项与已选情绪换算 Russell 坐标，纯函数便于单测。
  static (int valence, int arousal) deriveCoordinates({
    required int moodScore,
    required Set<String> emotions,
    int? feeling,
    int? tension,
    int? energy,
  }) {
    final moodAnchor = EmotionCatalog.valenceFromMood(moodScore);
    final double emotionV = emotions.isEmpty
        ? moodAnchor.toDouble()
        : (emotions
                .map((k) => EmotionCatalog.byKey[k]?.valence ?? 50)
                .reduce((a, b) => a + b) /
            emotions.length)
            .toDouble();
    final double emotionA = emotions.isEmpty
        ? 45.0
        : (emotions
                .map((k) => EmotionCatalog.byKey[k]?.arousal ?? 45)
                .reduce((a, b) => a + b) /
            emotions.length)
            .toDouble();

    final f = feeling;
    final t = tension;
    final e = energy;
    final double v = f == null
        ? (emotions.isEmpty ? moodAnchor.toDouble() : emotionV)
        : (f * 0.7 + emotionV * 0.3);

    double a;
    if (t == null && e == null) {
      a = emotionA;
    } else if (t == null) {
      a = e! * 0.4 + emotionA * 0.6;
    } else if (e == null) {
      a = t * 0.8 + emotionA * 0.2;
    } else {
      a = t * 0.65 + e * 0.2 + emotionA * 0.15;
    }
    return (v.round().clamp(0, 100), a.round().clamp(0, 100));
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

  void _applyCoordinates(BuildContext context, {Set<String>? nextEmotions}) {
    final coords = deriveCoordinates(
      moodScore: moodScore,
      emotions: nextEmotions ?? selected,
      feeling: feeling,
      tension: tension,
      energy: energy,
    );
    onValenceChanged(coords.$1);
    onArousalChanged(coords.$2);
  }

  void _toggleEmotion(BuildContext context, String key) {
    final next = Set<String>.from(selected);
    if (next.contains(key)) {
      next.remove(key);
    } else {
      if (next.length >= 5) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('最多选 5 个词，先点掉一个再选吧')),
        );
        return;
      }
      next.add(key);
    }
    onEmotionsChanged(next);
    _applyCoordinates(context, nextEmotions: next);
  }

  void _autoDetect(BuildContext context) {
    final text = contentCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('先写几句，再让心光帮你识别吧')),
      );
      return;
    }
    final result = LocalEmotion.estimate(
      text,
      'draft',
      moodScore: moodScore,
    );
    final detected = result.emotions
        .where(EmotionCatalog.byKey.containsKey)
        .take(3)
        .toSet();
    onEmotionsChanged(detected);
    final v = result.valence ?? valence;
    final a = result.arousal ?? arousal;
    onValenceChanged(v);
    onArousalChanged(a);
    onFeelingChanged(null);
    onTensionChanged(null);
    onEnergyChanged(null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '已按正文识别：${EmotionCatalog.labelOf(result.emotions.first)} · '
          '${describe(v, a)}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    '此刻更像哪些感受？',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '按白话选，最多 5 个；也可以让心光按正文自动识别',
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
        const SizedBox(height: 14),
        for (final group in _groups) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Text(
                  group.title,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: XgTheme.textMain),
                ),
                const SizedBox(width: 8),
                Text(
                  group.subtitle,
                  style: const TextStyle(fontSize: 11, color: XgTheme.textSub),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final key in group.keys)
                _EmotionChip(
                  def: EmotionCatalog.byKey[key]!,
                  selected: selected.contains(key),
                  onTap: () => _toggleEmotion(context, key),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        const Divider(color: XgTheme.divider, height: 24),
        const Text(
          '用大白话补两句，不用管什么坐标',
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: XgTheme.textMain),
        ),
        const SizedBox(height: 10),
        _PlainQuestion(
          question: '此刻心里整体更像？',
          options: _feelingOptions,
          value: feeling,
          onChanged: (v) {
            onFeelingChanged(v);
            _applyCoordinates(context);
          },
        ),
        _PlainQuestion(
          question: '身体和脑子是？',
          options: _tensionOptions,
          value: tension,
          onChanged: (v) {
            onTensionChanged(v);
            _applyCoordinates(context);
          },
        ),
        _PlainQuestion(
          question: '今天的电量？',
          options: _energyOptions,
          value: energy,
          onChanged: (v) {
            onEnergyChanged(v);
            _applyCoordinates(context);
          },
        ),
        const SizedBox(height: 10),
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
                child: Text(
                  '系统判断：${describe(valence, arousal)}',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: XgTheme.textMain),
                ),
              ),
            ],
          ),
        ),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            title: const Text(
              '给情绪雷达用的坐标（可展开查看）',
              style: TextStyle(fontSize: 11, color: XgTheme.textSub),
            ),
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '效价（愉悦程度）$valence / 100 · 唤醒（紧绷程度）$arousal / 100。'
                  '以上白话选择会自动换算，无需手动拖动。',
                  style: const TextStyle(
                      fontSize: 11, height: 1.6, color: XgTheme.textSub),
                ),
              ),
            ],
          ),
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
      visualDensity: VisualDensity.compact,
      onSelected: (_) => onTap(),
    );
  }
}

class _PlainQuestion extends StatelessWidget {
  final String question;
  final List<(String label, int value)> options;
  final int? value;
  final ValueChanged<int?> onChanged;

  const _PlainQuestion({
    required this.question,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: const TextStyle(fontSize: 12, color: XgTheme.textSub),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final opt in options)
                ChoiceChip(
                  label: Text(opt.$1),
                  selected: value == opt.$2,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    color: value == opt.$2
                        ? Colors.white
                        : XgTheme.textMain,
                  ),
                  selectedColor: XgTheme.primary,
                  backgroundColor: XgTheme.surface,
                  side: BorderSide(
                    color: value == opt.$2
                        ? XgTheme.primary
                        : XgTheme.divider,
                  ),
                  onSelected: (sel) => onChanged(sel ? opt.$2 : null),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
