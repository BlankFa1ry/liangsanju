import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/local_emotion.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analyze_dialog.dart';
import '../widgets/emotion_picker.dart';
import '../widgets/mood_selector.dart';

/// 日记编辑页：整体心情 1~5 级 + 直白情绪选择/自动识别 + 标签。
/// 抽象二维坐标由白话选择自动换算，不作为用户必填项。
class EditorPage extends StatefulWidget {
  final Diary? diary;

  const EditorPage({super.key, this.diary});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final TextEditingController _contentCtrl;
  late int _moodScore;
  late final Set<String> _tags;
  late final Set<String> _emotions;
  late int _valence;
  late int _arousal;
  int? _feeling;
  int? _tension;
  int? _energy;
  final TextEditingController _customTagCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _contentCtrl = TextEditingController(text: widget.diary?.content ?? '');
    _moodScore = widget.diary?.moodScore ?? 3;
    _tags = Set<String>.from(widget.diary?.tags ?? const []);
    _emotions = Set<String>.from(widget.diary?.emotions ?? const []);
    _valence = widget.diary?.valence ?? EmotionCatalog.valenceFromMood(_moodScore);
    _arousal = widget.diary?.arousal ?? 45;
    // 编辑旧日记时把已保存坐标反推为最接近的白话选项，便于继续微调。
    if (widget.diary?.valence != null) {
      final v = widget.diary!.valence!;
      _feeling = _closest(v, const [90, 70, 35, 15]);
    }
    if (widget.diary?.arousal != null) {
      final a = widget.diary!.arousal!;
      _tension = _closest(a, const [15, 38, 65, 88]);
      _energy = _closest(a, const [78, 52, 30, 15]);
    }
  }

  static int? _closest(int target, List<int> candidates) {
    var best = candidates.first;
    var bestDiff = (target - best).abs();
    for (final c in candidates.skip(1)) {
      final diff = (target - c).abs();
      if (diff < bestDiff) {
        best = c;
        bestDiff = diff;
      }
    }
    return best;
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    _customTagCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _contentCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('先写点什么再保存吧')),
      );
      return;
    }
    setState(() => _saving = true);
    final state = context.read<AppState>();
    final config = state.aiConfig;
    try {
      // 未选情绪且未作答白话问题时，按正文与自评分自动推断，保证统计雷达有数据。
      var emotions = _emotions.toList();
      var valence = _valence;
      var arousal = _arousal;
      if (emotions.isEmpty && _feeling == null && _tension == null && _energy == null) {
        final inferred = LocalEmotion.estimate(
          text,
          widget.diary?.id ?? 'draft',
          moodScore: _moodScore,
        );
        emotions = inferred.emotions.take(3).toList();
        valence = inferred.valence ?? valence;
        arousal = inferred.arousal ?? arousal;
      }
      final saved = await state.saveDiary(
        id: widget.diary?.id,
        content: text,
        moodScore: _moodScore,
        tags: _tags.toList(),
        emotions: emotions,
        valence: valence,
        arousal: arousal,
      );
      if (!mounted) return;
      if (config.autoAnalyze && config.isConfigured) {
        await showAnalyzeFlow(context, saved);
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.diary == null ? '写一篇日记' : '编辑日记'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(
              '保存',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _saving ? XgTheme.textSub : XgTheme.primary,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            TextField(
              controller: _contentCtrl,
              maxLines: null,
              minLines: 7,
              style: const TextStyle(
                fontSize: 15,
                height: 1.75,
                color: XgTheme.textMain,
              ),
              decoration: const InputDecoration(
                hintText: '此刻发生了什么？身体和心里有什么感觉…',
                border: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const Divider(color: XgTheme.divider, height: 32),
            const Text(
              '整体心情（1~5 级）',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain),
            ),
            const SizedBox(height: 14),
            MoodSelector(
              value: _moodScore,
              onChanged: (v) => setState(() {
                _moodScore = v;
                final coords = EmotionPicker.deriveCoordinates(
                  moodScore: v,
                  emotions: _emotions,
                  feeling: _feeling,
                  tension: _tension,
                  energy: _energy,
                );
                _valence = coords.$1;
                _arousal = coords.$2;
              }),
            ),
            const SizedBox(height: 28),
            EmotionPicker(
              contentCtrl: _contentCtrl,
              moodScore: _moodScore,
              selected: _emotions,
              valence: _valence,
              arousal: _arousal,
              onEmotionsChanged: (v) => setState(() => _emotions = v),
              onValenceChanged: (v) => setState(() => _valence = v),
              onArousalChanged: (v) => setState(() => _arousal = v),
              feeling: _feeling,
              tension: _tension,
              energy: _energy,
              onFeelingChanged: (v) => setState(() => _feeling = v),
              onTensionChanged: (v) => setState(() => _tension = v),
              onEnergyChanged: (v) => setState(() => _energy = v),
            ),
            const SizedBox(height: 28),
            const Text(
              '标签（可选）',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in XgConstants.quickTags)
                  ChoiceChip(
                    label: Text('#$tag'),
                    selected: _tags.contains(tag),
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: _tags.contains(tag)
                          ? Colors.white
                          : XgTheme.textSub,
                    ),
                    selectedColor: XgTheme.primary,
                    backgroundColor: XgTheme.surface,
                    side: BorderSide(
                      color: _tags.contains(tag)
                          ? XgTheme.primary
                          : XgTheme.divider,
                    ),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _tags.add(tag);
                      } else {
                        _tags.remove(tag);
                      }
                    }),
                  ),
                for (final tag in _tags.where(
                    (t) => !XgConstants.quickTags.contains(t)))
                  InputChip(
                    label: Text('#$tag'),
                    onDeleted: () => setState(() => _tags.remove(tag)),
                    labelStyle: const TextStyle(
                        fontSize: 12, color: XgTheme.primary),
                    backgroundColor: XgTheme.primarySoft,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customTagCtrl,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      hintText: '自定义标签，回车添加',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onSubmitted: (_) => _addCustomTag(),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _addCustomTag,
                  child: const Text('添加'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _addCustomTag() {
    final tag = _customTagCtrl.text.trim().replaceAll('#', '');
    if (tag.isEmpty) return;
    setState(() => _tags.add(tag));
    _customTagCtrl.clear();
  }
}
