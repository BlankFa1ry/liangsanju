import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analyze_dialog.dart';
import '../widgets/emotion_picker.dart';
import '../widgets/mood_selector.dart';

/// 日记编辑页：1~5 级自评 + Plutchik 具体情绪多选 + Russell 二维坐标。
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
      final saved = await state.saveDiary(
        id: widget.diary?.id,
        content: text,
        moodScore: _moodScore,
        tags: _tags.toList(),
        emotions: _emotions.toList(),
        valence: _valence,
        arousal: _arousal,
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
                if (_emotions.isEmpty) {
                  _valence = EmotionCatalog.valenceFromMood(v);
                }
              }),
            ),
            const SizedBox(height: 28),
            EmotionPicker(
              selected: _emotions,
              valence: _valence,
              arousal: _arousal,
              onEmotionsChanged: (v) => setState(() => _emotions = v),
              onValenceChanged: (v) => setState(() => _valence = v),
              onArousalChanged: (v) => setState(() => _arousal = v),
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
