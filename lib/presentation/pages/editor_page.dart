import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/emotion_scale.dart';
import '../../core/local_emotion.dart';
import '../../core/motion.dart';
import '../../core/quote_selector.dart';
import '../../core/self_care.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analyze_dialog.dart';
import '../widgets/detect_emotion_bar.dart';
import '../widgets/emotion_picker.dart';
import '../widgets/mood_selector.dart';

/// 日记编辑页：正文 → 按正文识别（自动/手动）→ 只读整体心情 → 一次性情绪选择 → 可选补充标签。
/// 1~5 级整体评分完全由正文识别/所选情绪自动推断，仅作展示与时间轴筛选口径。
/// V3.7 减压：正文停顿自动识别，标签默认折叠，「留一句给未来的自己」移到保存后弹窗。
class EditorPage extends StatefulWidget {
  final Diary? diary;

  const EditorPage({super.key, this.diary});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final TextEditingController _contentCtrl;
  late int _moodScore;
  // V3.8：固定先验锚点，绝不把上一轮引擎推断出的 _moodScore 回灌给下一轮，
  // 杜绝「越写越极端」的正反馈漂移，保证同一段文字重测结果稳定。
  late int _baseMoodScore;
  late Set<String> _tags;
  // V3.2.1 修复：必须是可重新赋值的 late（非 late final），
  // 否则 initState 首次赋值后，每次点击细项情绪触发 onEmotionsChanged 都会抛
  // LateInitializationError: Field '_emotions' has already been initialized，
  // 导致「细项词点不动 / 预选难过一直高亮」。
  late Set<String> _emotions;
  late String? _macroKey;
  late int _valence;
  late int _arousal;
  final TextEditingController _customTagCtrl = TextEditingController();
  final FocusNode _contentFocus = FocusNode();
  bool _saving = false;
  // V3.6：写作引导默认折叠，不增加日常记录成本。
  bool _showPrompts = false;
  // V3.7：标签默认折叠；正文停顿自动识别，用户手改过情绪后不再自动覆盖。
  bool _showTags = false;
  bool _userTouchedEmotions = false;
  bool _autoDetected = false;
  Timer? _autoDetectTimer;

  @override
  void initState() {
    super.initState();
    _contentCtrl = TextEditingController(text: widget.diary?.content ?? '');
    _contentCtrl.addListener(_onContentChanged);
    _moodScore = widget.diary?.moodScore ?? 3;
    _baseMoodScore = _moodScore;
    _tags = Set<String>.from(widget.diary?.tags ?? const []);
    _emotions = Set<String>.from(widget.diary?.emotions ?? const []);
    // 旧日记按首个情绪反推大方向，保证升级后仍可继续编辑。
    _macroKey = _emotions.isEmpty
        ? null
        : EmotionCatalog.byKey[_emotions.first]?.macro;
    final fallback = EmotionPicker.deriveCoordinates(
      macroKey: _macroKey,
      emotions: _emotions,
      moodScore: _moodScore,
    );
    _valence = widget.diary?.valence ?? fallback.$1;
    _arousal = widget.diary?.arousal ?? fallback.$2;
  }

  @override
  void dispose() {
    _autoDetectTimer?.cancel();
    _contentCtrl.dispose();
    _customTagCtrl.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  /// 正文停顿 1.2 秒后静默识别一次：情绪不好时连「按正文识别」也不必点。
  /// 用户手动改过大方向/细项词后停止自动覆盖，按钮仍可随时手动重算。
  void _onContentChanged() {
    _autoDetectTimer?.cancel();
    if (_userTouchedEmotions) return;
    final text = _contentCtrl.text.trim();
    if (text.length < 4) return;
    _autoDetectTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted || _userTouchedEmotions) return;
      final latest = _contentCtrl.text.trim();
      if (latest.length < 4) return;
      final result = LocalEmotion.assess(
        latest,
        moodScore: _baseMoodScore,
        seed: 'draft|$latest',
      );
      setState(() {
        _macroKey = result.macroKey;
        _emotions = result.suggestedEmotions.take(3).toSet();
        _valence = result.analysis.valence ?? 50;
        _arousal = result.analysis.arousal ?? 45;
        _moodScore = EmotionScale.moodFromValence(_valence);
        _autoDetected = true;
      });
    });
  }

  /// 大方向/具体词变化时，自动同步 1~5 级评分，保证筛选口径一致。
  void _syncMoodFromEmotion(String? macroKey, Set<String> emotions) {
    final coords = EmotionPicker.deriveCoordinates(
      macroKey: macroKey,
      emotions: emotions,
      moodScore: _moodScore,
    );
    _valence = coords.$1;
    _arousal = coords.$2;
    if (macroKey != null || emotions.isNotEmpty) {
      _moodScore = EmotionScale.moodFromValence(coords.$1);
    }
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
      var emotions = _emotions.toList();
      var valence = _valence;
      var arousal = _arousal;
      if (emotions.isEmpty && _macroKey == null) {
        // 用户未作任何情绪选择时，本地引擎按正文与自评分兜底推断。
        final inferred = LocalEmotion.estimate(
          text,
          widget.diary?.id ?? 'draft',
          moodScore: _baseMoodScore,
        );
        emotions = inferred.emotions.take(3).toList();
        valence = inferred.valence ?? valence;
        arousal = inferred.arousal ?? arousal;
      } else if (emotions.isEmpty && _macroKey != null) {
        // 仅选了大方向：写入代表性情绪，保证统计与筛选有据可查。
        final rep = EmotionCatalog.macroByKey[_macroKey]?.representative;
        if (rep != null) emotions = [rep];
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
      // V3.7：保存已完成，再温和问一句是否额外留作心语，避免把「留一句」误读成保存条件。
      await _askKeepForFuture(context, state, saved);
      if (!mounted) return;
      if (config.autoAnalyze && config.isConfigured) {
        await showAnalyzeFlow(context, saved);
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _askKeepForFuture(
    BuildContext context,
    AppState state,
    Diary saved,
  ) async {
    if (state.personalQuoteFor(saved.id) != null) return;
    final candidates = QuoteSelector.extractCandidates(saved.content);
    if (candidates.isEmpty) return;
    var picked = candidates.first;
    final keep = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('给未来的自己留一句？'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '日记已经保存好了。挑一句存进「我的心语」，'
                '以后会偶尔回到主屏和桌面，像一份小惊喜。',
                style: TextStyle(fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
              ),
              const SizedBox(height: 12),
              for (final item in candidates.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                    onTap: () => setLocal(() => picked = item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: picked == item
                            ? XgTheme.primarySoft
                            : XgTheme.surface,
                        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                        border: Border.all(
                          color: picked == item
                              ? XgTheme.primary
                              : XgTheme.divider,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            picked == item
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            size: 16,
                            color: XgTheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item,
                              style: TextStyle(
                                  fontSize: XgTheme.fontBody, color: XgTheme.textMain),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('不用了，返回'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('留一句给未来'),
            ),
          ],
        ),
      ),
    );
    if (keep != true || !mounted) return;
    try {
      await state.savePersonalQuote(diaryId: saved.id, text: picked);
    } catch (_) {
      // 抽句不满足心语长度时静默跳过，不影响已保存的日记。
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
                fontSize: XgTheme.fontSectionTitle,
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
              focusNode: _contentFocus,
              maxLines: null,
              minLines: 5,
              style: TextStyle(
                fontSize: XgTheme.fontSectionTitle,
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
            // V4 输入框聚焦：底部细线从中间向两侧生长 120ms，失焦缩回。
            _FocusGrowUnderline(focusNode: _contentFocus),
            const SizedBox(height: 8),
            _WritingGuide(
              expanded: _showPrompts,
              onToggle: () => setState(() => _showPrompts = !_showPrompts),
              onPick: (prompt) {
                final current = _contentCtrl.text;
                final prefix = current.isEmpty
                    ? ''
                    : (current.endsWith('\n') ? '' : '\n');
                final next = '$current$prefix$prompt ';
                _contentCtrl.text = next;
                _contentCtrl.selection =
                    TextSelection.collapsed(offset: next.length);
                setState(() => _showPrompts = false);
              },
            ),
            Divider(color: XgTheme.divider, height: 24),
            // V3.3.2：写完正文后的第一个操作就是识别，不需要手动点任何评分。
            DetectEmotionBar(
              contentCtrl: _contentCtrl,
              moodScore: _moodScore,
              onDetected: (d) => setState(() {
                _macroKey = d.macroKey;
                _emotions = Set<String>.from(d.emotions);
                _valence = d.valence;
                _arousal = d.arousal;
                _moodScore = d.moodScore;
              }),
            ),
            const SizedBox(height: 16),
            // 整体心情是识别/选择的结果，只读展示，不提供点选。
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: XgTheme.surface,
                borderRadius: BorderRadius.circular(XgTheme.radiusCard),
                border: Border.all(color: XgTheme.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '整体心情',
                        style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.textMain),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '由正文识别或所选情绪自动判断，无需点选',
                          style:
                              TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  MoodSelector(
                    value: _moodScore,
                    readOnly: true,
                    onChanged: (_) {},
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            EmotionPicker(
              contentCtrl: _contentCtrl,
              moodScore: _moodScore,
              macroKey: _macroKey,
              selected: _emotions,
              valence: _valence,
              arousal: _arousal,
              onMacroChanged: (v) => setState(() {
                _userTouchedEmotions = true;
                _autoDetected = false;
                _autoDetectTimer?.cancel();
                _macroKey = v;
                _syncMoodFromEmotion(v, _emotions);
              }),
              onEmotionsChanged: (v) => setState(() {
                _userTouchedEmotions = true;
                _autoDetected = false;
                _autoDetectTimer?.cancel();
                _emotions = v;
                _syncMoodFromEmotion(_macroKey, v);
              }),
              onValenceChanged: (v) => setState(() => _valence = v),
              onArousalChanged: (v) => setState(() => _arousal = v),
              autoDetected: _autoDetected,
            ),
            const SizedBox(height: 20),
            // V3.7：标签默认折叠，情绪低落时不必再面对一整片可选控件。
            AnimatedContainer(
              duration: XgMotion.duration(context, XgMotion.fast),
              curve: XgMotion.standard,
              decoration: BoxDecoration(
                color: XgTheme.surface,
                borderRadius: BorderRadius.circular(XgTheme.radiusButton),
                border: Border.all(color: XgTheme.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(XgTheme.radiusButton),
                    onTap: () => setState(() => _showTags = !_showTags),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Icon(Icons.label_outline,
                              size: 16, color: XgTheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _tags.isEmpty
                                  ? '补充：标签（可选）'
                                  : '补充：标签（已选 ${_tags.length}）',
                              style: TextStyle(
                                  fontSize: XgTheme.fontBody,
                                  fontWeight: FontWeight.w600,
                                  color: XgTheme.textMain),
                            ),
                          ),
                          Icon(
                            _showTags
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 18,
                            color: XgTheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showTags) ...[
                    Padding(
                      padding: EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: Text(
                        '标记「工作 / 睡眠」等场景，洞察页会据此复盘哪些场景常伴随哪些情绪；不填完全不影响使用。',
                        style:
                            TextStyle(fontSize: XgTheme.fontLabel, height: 1.5, color: XgTheme.textSub),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in XgConstants.quickTags)
                            ChoiceChip(
                              label: Text('#$tag'),
                              selected: _tags.contains(tag),
                              showCheckmark: false,
                              labelStyle: TextStyle(
                                fontSize: XgTheme.fontBody,
                                color: _tags.contains(tag)
                                    ? XgTheme.onPrimary
                                    : XgTheme.textSub,
                              ),
                              selectedColor: XgTheme.primary,
                              backgroundColor: XgTheme.background,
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
                              labelStyle: TextStyle(
                                  fontSize: XgTheme.fontBody, color: XgTheme.primary),
                              backgroundColor: XgTheme.primarySoft,
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _customTagCtrl,
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                hintText: '自定义标签，回车添加',
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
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
                    ),
                  ],
                ],
              ),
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

/// 三分钟写作引导（V3.6）：默认折叠，点开只提供三问，
/// 点任一问即插入正文，不强制回答、不打断自由书写。
class _WritingGuide extends StatelessWidget {
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onPick;

  const _WritingGuide({
    required this.expanded,
    required this.onToggle,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: XgMotion.duration(context, XgMotion.fast),
      curve: XgMotion.standard,
      decoration: BoxDecoration(
        color: expanded ? XgTheme.primarySoft : XgTheme.surface,
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
        border: Border.all(color: XgTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.help_outline,
                      size: 16, color: XgTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '不知道写什么？三问引导',
                      style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          fontWeight: FontWeight.w600,
                          color: XgTheme.primary),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                    color: XgTheme.primary,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(
                '点一句插进正文，接着写就好，不必全部回答。',
                style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
              ),
            ),
            for (final prompt in SelfCare.writingPrompts)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                  onTap: () => onPick(prompt),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 8),
                    child: Row(
                      children: [
                        Icon(Icons.add_circle_outline,
                            size: 15, color: XgTheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            prompt,
                            style: TextStyle(
                                fontSize: XgTheme.fontBody, color: XgTheme.textMain),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// 输入框聚焦下划线（V4）：聚焦时从中间向两侧生长，失焦缩回；减少动效时直接切换。
class _FocusGrowUnderline extends StatefulWidget {
  final FocusNode focusNode;

  const _FocusGrowUnderline({required this.focusNode});

  @override
  State<_FocusGrowUnderline> createState() => _FocusGrowUnderlineState();
}

class _FocusGrowUnderlineState extends State<_FocusGrowUnderline> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant _FocusGrowUnderline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focusNode.hasFocus;
    final duration = XgMotion.reduced(context)
        ? Duration.zero
        : const Duration(milliseconds: 120);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: focused ? 1 : 0),
      duration: duration,
      curve: XgMotion.standard,
      builder: (context, v, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(v, 1, 1),
        child: child,
      ),
      child: Container(
        height: 1.5,
        decoration: BoxDecoration(
          color: XgTheme.primary.withValues(alpha: 0.30),
          borderRadius: BorderRadius.circular(XgTheme.radiusPill),
        ),
      ),
    );
  }
}

