import 'dart:async';
import 'dart:math' as math;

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
import '../../data/voice_note_service.dart';
import '../../data/voice_note_store.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analyze_dialog.dart';
import '../widgets/emotion_picker.dart';
import '../widgets/mood_selector.dart';
import '../widgets/xg_button.dart';
import '../widgets/xg_page.dart';
import '../widgets/xg_ripple_reveal.dart';

import '../widgets/xg_toast.dart';
/// 日记编辑页（V1.0.1「先写，后浮现」，V1.0.2 明确触发机制）：
/// - 初始只有日期、白色大留白写作卡、录音按钮和「写完了」，不再一进来就铺一片情绪控件；
/// - 触发情绪浮现有两条明确路径：① 正文满 4 个字后停笔 1 秒自动触发；
///   ② 随时点底部「写完了」立即触发（首次点击只分析，第二次点「保存」才落库）；
/// - 写作卡下方实时提示当前处于哪一步，不用猜什么时候出现；
/// - 语音便签：点麦克风录一段，可回放/删除，随日记绑定保存在本机；
/// - 内部字段、识别与兜底口径不变，仅调整呈现时机与动效。
class EditorPage extends StatefulWidget {
  final Diary? diary;

  const EditorPage({super.key, this.diary});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final TextEditingController _contentCtrl;
  late int _moodScore;
  late int _baseMoodScore;
  late Set<String> _tags;
  late Set<String> _emotions;
  late String? _macroKey;
  late int _valence;
  late int _arousal;
  final TextEditingController _customTagCtrl = TextEditingController();
  final FocusNode _contentFocus = FocusNode();
  bool _saving = false;
  bool _showPrompts = false;
  bool _showTags = false;
  bool _userTouchedEmotions = false;
  bool _autoDetected = false;
  Timer? _autoDetectTimer;

  // V1.0.1：情绪区默认隐藏，分析后以涟漪浮现一次。
  bool _revealEmotions = false;
  bool _playRipple = false;
  bool _didRipple = false;
  int _rippleEpoch = 0;

  // V1.0.1：语音便签。V1.1：录音时边说边出字。
  String? _voicePath;
  int _voiceMs = 0;
  bool _recording = false;
  bool _finalizing = false;
  bool _playingVoice = false;
  bool _transcribing = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  Timer? _playTimer;
  StreamSubscription<VoiceAsrEvent>? _asrSub;
  String _voicePrefix = '';
  String _liveTranscript = '';
  bool _liveTextDone = false;
  String _asrMessage = '';
  bool _asrError = false;

  @override
  void initState() {
    super.initState();
    _contentCtrl = TextEditingController(text: widget.diary?.content ?? '');
    _contentCtrl.addListener(_onContentChanged);
    _moodScore = widget.diary?.moodScore ?? 3;
    _baseMoodScore = _moodScore;
    _tags = Set<String>.from(widget.diary?.tags ?? const []);
    _emotions = Set<String>.from(widget.diary?.emotions ?? const []);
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
    final diary = widget.diary;
    if (diary != null) _loadVoice(diary.id);
    _asrSub = VoiceNoteService.asrEvents.listen(_onAsrEvent);
    // 后台预热离线识别模型，开口后第一句更快出现。
    VoiceNoteService.warmUp();
  }

  Future<void> _loadVoice(String diaryId) async {
    final v = await VoiceNoteStore.get(diaryId);
    if (!mounted || v == null) return;
    setState(() {
      _voicePath = v.path;
      _voiceMs = v.ms;
    });
  }

  @override
  void dispose() {
    _autoDetectTimer?.cancel();
    _recordTimer?.cancel();
    _playTimer?.cancel();
    _asrSub?.cancel();
    if (_recording || _finalizing) VoiceNoteService.cancel();
    if (_playingVoice) VoiceNoteService.stopPlay();
    _contentCtrl.dispose();
    _customTagCtrl.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  void _onAsrEvent(VoiceAsrEvent ev) {
    if (!mounted) return;
    final current = VoiceNoteService.currentSession;
    if (ev.session != 0 && current != 0 && ev.session != current) return;
    if (ev.isPartial) {
      if (!_recording || _finalizing) return;
      if (ev.text.trim().isEmpty) return;
      setState(() {
        _liveTranscript = ev.text;
        _asrMessage = '';
      });
      _applyLiveText(ev.text);
    } else if (ev.isFinal) {
      final t = ev.text.trim();
      if (t.isNotEmpty) {
        setState(() => _liveTranscript = t);
        _applyLiveText(t);
      }
      if (!mounted) return;
      setState(() {
        _liveTextDone = t.isNotEmpty;
        if (t.isEmpty &&
            _liveTranscript.trim().isEmpty &&
            _asrMessage.isEmpty) {
          _asrMessage = '没听清，再说一次试试';
          _asrError = true;
        }
      });
    } else if (ev.isError) {
      setState(() {
        _asrError = true;
        _asrMessage = ev.message?.trim().isNotEmpty == true
            ? '本机转文字暂时不可用：${ev.message!.trim()}'
            : '本机转文字暂时不可用，先替你录下来了';
      });
      _snack('语音已录下，但实时转文字没成功，可稍后点「转成文字」重试');
    }
  }

  /// 把实时识别到的累计文字续写到录音前已有正文后面，光标始终跟在句尾。
  void _applyLiveText(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    final prefix = _voicePrefix;
    final needBreak = prefix.isNotEmpty &&
        !prefix.endsWith('\n') &&
        !prefix.endsWith('。') &&
        !prefix.endsWith('，') &&
        !prefix.endsWith('.') &&
        !prefix.endsWith(',') &&
        !prefix.endsWith('！') &&
        !prefix.endsWith('？');
    final next = '$prefix${needBreak ? '\n' : ''}$t';
    if (next == _contentCtrl.text) return;
    _contentCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  /// 正文停顿 1.2 秒后静默识别一次，并让情绪区以涟漪浮现（只播一次）。
  void _onContentChanged() {
    _autoDetectTimer?.cancel();
    if (_userTouchedEmotions) return;
    if (_recording || _finalizing) return;
    final text = _contentCtrl.text.trim();
    if (text.length < 4) return;
    _autoDetectTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted || _userTouchedEmotions) return;
      final latest = _contentCtrl.text.trim();
      if (latest.length < 4) return;
      _analyzeAndReveal(latest);
    });
  }

  void _analyzeAndReveal(String text) {
    _autoDetectTimer?.cancel();
    final result = LocalEmotion.assess(
      text,
      moodScore: _baseMoodScore,
      seed: 'draft|$text',
    );
    setState(() {
      _macroKey = result.macroKey;
      _emotions = result.suggestedEmotions.take(3).toSet();
      _valence = result.analysis.valence ?? 50;
      _arousal = result.analysis.arousal ?? 45;
      _moodScore = EmotionScale.moodFromValence(_valence);
      _autoDetected = true;
      _revealEmotions = true;
      if (!_didRipple) {
        _didRipple = true;
        _playRipple = true;
        _rippleEpoch++;
      }
    });
  }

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

  // ------------------------- 语音便签 -------------------------

  void _snack(String msg) {
    if (!mounted) return;
    showXgToast(context, msg);
  }

  Future<void> _toggleRecord() async {
    if (_finalizing) return;
    if (_recording) {
      await _stopRecord();
      return;
    }
    final ok = await VoiceNoteService.requestPermission();
    if (!mounted) return;
    if (!ok) {
      _snack('需要麦克风权限才能录音');
      return;
    }
    await _stopPlayback();
    final path = await VoiceNoteService.start();
    if (!mounted) return;
    if (path == null) {
      _snack('没能开始录音，请稍后再试');
      return;
    }
    setState(() {
      _voicePath = path;
      _voiceMs = 0;
      _transcribing = false;
      _recording = true;
      _finalizing = false;
      _recordSeconds = 0;
      _voicePrefix = _contentCtrl.text;
      _liveTranscript = '';
      _liveTextDone = false;
      _asrMessage = '';
      _asrError = false;
    });
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _recordSeconds++);
      if (_recordSeconds >= VoiceNoteService.maxSeconds) _stopRecord();
    });
  }

  Future<void> _stopRecord() async {
    if (_finalizing) return;
    _recordTimer?.cancel();
    final fallbackMs = _recordSeconds * 1000;
    if (mounted) {
      setState(() {
        _finalizing = true;
        _recordSeconds = 0;
      });
    }
    final ms = await VoiceNoteService.stop();
    if (!mounted) return;
    setState(() {
      _recording = false;
      _finalizing = false;
      _voiceMs = ms > 0 ? ms : fallbackMs;
    });
    if (_voiceMs <= 0) {
      _discardVoice();
      return;
    }
    if (_liveTranscript.trim().isNotEmpty) {
      _snack('已边说边转成文字');
    } else if (!_asrError && _asrMessage.isEmpty) {
      setState(() => _asrMessage = '没听清，再说一次试试');
    }
    // 录音期间不抢着浮现情绪；停止后再按「停笔 1 秒」的同一套机制触发。
    _onContentChanged();
  }

  Future<void> _cancelRecord() async {
    _recordTimer?.cancel();
    await VoiceNoteService.cancel();
    if (!mounted) return;
    if (_liveTranscript.trim().isNotEmpty && _contentCtrl.text != _voicePrefix) {
      _contentCtrl.value = TextEditingValue(
        text: _voicePrefix,
        selection: TextSelection.collapsed(offset: _voicePrefix.length),
      );
    }
    setState(() {
      _recording = false;
      _finalizing = false;
      _voicePath = null;
      _voiceMs = 0;
      _recordSeconds = 0;
      _liveTranscript = '';
      _liveTextDone = false;
      _asrMessage = '';
      _asrError = false;
    });
  }

  Future<void> _discardVoice() async {
    final p = _voicePath;
    if (p != null) await VoiceNoteService.delete(p);
    if (!mounted) return;
    setState(() {
      _voicePath = null;
      _voiceMs = 0;
      _transcribing = false;
      _asrMessage = '';
      _liveTextDone = false;
    });
  }

  /// 兜底通道：录完后的语音便签仍可手动再转一次，直接续写进日记正文。
  Future<void> _transcribeVoice() async {
    final p = _voicePath;
    if (p == null || _transcribing || _recording || _finalizing) return;
    await _stopPlayback();
    if (!mounted) return;
    setState(() {
      _transcribing = true;
      _asrError = false;
      _asrMessage = '';
    });
    final text = await VoiceNoteService.transcribe(p);
    if (!mounted || _voicePath != p) return;
    setState(() => _transcribing = false);
    if (text == null) {
      _snack('这段语音暂时没转出来，再说一次试试');
      return;
    }
    final t = text.trim();
    if (t.isEmpty) {
      _snack('没听清，再说一次试试');
      return;
    }
    final cur = _contentCtrl.text;
    final needBreak = cur.isNotEmpty &&
        !cur.endsWith('\n') &&
        !cur.endsWith('。') &&
        !cur.endsWith('，') &&
        !cur.endsWith('.') &&
        !cur.endsWith(',') &&
        !cur.endsWith('！') &&
        !cur.endsWith('？');
    final next = '$cur${needBreak ? '\n' : ''}$t';
    _contentCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    setState(() => _liveTranscript = t);
    _snack('已转成文字，写进了日记');
  }

  Future<void> _stopPlayback() async {
    _playTimer?.cancel();
    if (!_playingVoice) return;
    await VoiceNoteService.stopPlay();
    if (mounted && _playingVoice) setState(() => _playingVoice = false);
  }

  Future<void> _togglePlay() async {
    final p = _voicePath;
    if (p == null) return;
    if (_playingVoice) {
      await _stopPlayback();
      return;
    }
    final ok = await VoiceNoteService.play(p);
    if (!mounted) return;
    if (!ok) {
      _snack('这段语音暂时播放不了');
      return;
    }
    setState(() => _playingVoice = true);
    _playTimer?.cancel();
    _playTimer = Timer(
      Duration(milliseconds: _voiceMs > 0 ? _voiceMs : 1),
      () {
        if (mounted) setState(() => _playingVoice = false);
      },
    );
  }

  // ------------------------- 保存 -------------------------

  Future<void> _finishTap() async {
    if (_saving) return;
    if (!_revealEmotions) {
      final text = _contentCtrl.text.trim();
      if (text.isEmpty) {
        _snack('先写点什么再保存吧');
        return;
      }
      // V1.0.2：不管写了几个字，第一次点「写完了」都先让情绪浮现，
      // 再由用户确认「保存」，触发机制始终一致、可预期。
      _contentFocus.unfocus();
      _analyzeAndReveal(text);
      return;
    }
    await _save();
  }

  Future<void> _save() async {
    final text = _contentCtrl.text.trim();
    if (text.isEmpty) {
      _snack('先写点什么再保存吧');
      return;
    }
    if (_recording) await _stopRecord();
    await _stopPlayback();
    setState(() => _saving = true);
    if (!mounted) return;
    final state = context.read<AppState>();
    final config = state.aiConfig;
    try {
      var emotions = _emotions.toList();
      var valence = _valence;
      var arousal = _arousal;
      if (emotions.isEmpty && _macroKey == null) {
        final inferred = LocalEmotion.estimate(
          text,
          widget.diary?.id ?? 'draft',
          moodScore: _baseMoodScore,
        );
        emotions = inferred.emotions.take(3).toList();
        valence = inferred.valence ?? valence;
        arousal = inferred.arousal ?? arousal;
      } else if (emotions.isEmpty && _macroKey != null) {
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
      // 语音便签随日记绑定（仅本机）。
      final voice = _voicePath;
      if (voice != null && _voiceMs > 0) {
        await VoiceNoteStore.attach(saved.id, voice, _voiceMs);
      } else if (voice == null && widget.diary != null) {
        await VoiceNoteStore.remove(saved.id);
      }
      if (!mounted) return;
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
                style: TextStyle(
                    fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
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
                            : XgTheme.chipBg,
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
                                  fontSize: XgTheme.fontBody,
                                  color: XgTheme.textMain),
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

  // ------------------------- 界面 -------------------------

  String get _dateLabel {
    final t = widget.diary?.createdTime ?? DateTime.now();
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return '${t.month}月${t.day}日 · 周${weekdays[t.weekday - 1]}';
  }

  static String _mmss(int ms) {
    final s = (ms / 1000).round();
    final m = s ~/ 60;
    final sec = s % 60;
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isEdit = widget.diary != null;
    return Scaffold(
      backgroundColor: XgTheme.background,
      body: XgBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: Row(
                  children: [
                    XgIconButton(
                      icon: Icons.close_rounded,
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            isEdit ? '编辑日记' : '写两三句',
                            style: TextStyle(
                              fontSize: XgTheme.fontSectionTitle,
                              fontWeight: FontWeight.w700,
                              color: XgTheme.textMain,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _dateLabel,
                            style: TextStyle(
                              fontSize: XgTheme.fontLabel,
                              color: XgTheme.textSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  children: [
                    _buildWritingCard(),
                    if (_recording || _finalizing || _voicePath != null) ...[
                      const SizedBox(height: 12),
                      _buildVoicePanel(),
                    ],
                    if (_revealEmotions) ...[
                      const SizedBox(height: 18),
                      XgRippleReveal(
                        key: ValueKey<String>('ripple-$_rippleEpoch'),
                        animate: _playRipple,
                        showRings: _playRipple,
                        children: [
                          _buildMoodCard(),
                          const SizedBox(height: 16),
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
                            onValenceChanged: (v) =>
                                setState(() => _valence = v),
                            onArousalChanged: (v) =>
                                setState(() => _arousal = v),
                            autoDetected: _autoDetected,
                          ),
                          const SizedBox(height: 16),
                          _buildTagsCard(),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 18),
                      if (isEdit)
                        Align(
                          alignment: Alignment.center,
                          child: XgChoicePill(
                            label: '调整情绪',
                            icon: Icons.tune_rounded,
                            selected: false,
                            onTap: () => setState(() {
                              _revealEmotions = true;
                              _playRipple = false;
                              _didRipple = true;
                            }),
                          ),
                        )
                      else
                        _RevealHint(contentCtrl: _contentCtrl),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: XgButton(
                  key: const ValueKey<String>('editor-finish-btn'),
                  label: _saving ? '保存中…' : (_revealEmotions ? '保存' : '写完了'),
                  variant: XgButtonVariant.tonal,
                  icon: _revealEmotions ? Icons.check_rounded : Icons.edit_outlined,
                  expand: true,
                  height: 48,
                  onPressed: _saving ? null : _finishTap,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWritingCard() {
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey<String>('editor-content'),
            controller: _contentCtrl,
            focusNode: _contentFocus,
            maxLines: null,
            minLines: 8,
            style: TextStyle(
              fontSize: XgTheme.fontSectionTitle,
              height: 1.8,
              color: XgTheme.textMain,
            ),
            decoration: InputDecoration(
              hintText: '此刻，想对自己说点什么…',
              hintStyle: TextStyle(
                fontSize: XgTheme.fontSectionTitle,
                height: 1.8,
                color: XgTheme.textSub.withValues(alpha: 0.55),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          _FocusGrowUnderline(focusNode: _contentFocus),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: XgChoicePill(
                    label: '写不出？',
                    icon: Icons.auto_awesome_outlined,
                    selected: false,
                    dense: true,
                    onTap: () => setState(() => _showPrompts = !_showPrompts),
                  ),
                ),
              ),
              _MicButton(
                recording: _recording,
                busy: _finalizing,
                onTap: _toggleRecord,
              ),
            ],
          ),
          if (_showPrompts) ...[
            const SizedBox(height: 10),
            _WritingGuide(
              expanded: true,
              onToggle: () => setState(() => _showPrompts = false),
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
          ],
        ],
      ),
    );
  }

  Widget _buildMoodCard() {
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '今天大概是',
                style: TextStyle(
                  fontSize: XgTheme.fontSectionTitle,
                  fontWeight: FontWeight.w700,
                  color: XgTheme.textMain,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '由正文识别或所选情绪自动判断',
                  style: TextStyle(
                    fontSize: XgTheme.fontLabel,
                    color: XgTheme.textSub,
                  ),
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
    );
  }

  Widget _buildVoicePanel() {
    final live = _recording || _finalizing;
    final label = _finalizing
        ? '正在收尾最后一句…'
        : _recording
            ? '正在听，边说边出字  ${_mmss(_recordSeconds * 1000)} / 05:00'
            : '语音便签  ${_mmss(_voiceMs)}';
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _LiveDot(active: _recording && !_finalizing),
              const SizedBox(width: 10),
              if (_recording && !_finalizing) ...[
                _VoiceWave(active: true),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: XgTheme.fontBody,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (_recording && !_finalizing) ...[
                XgChoicePill(
                  label: '取消',
                  selected: false,
                  dense: true,
                  onTap: _cancelRecord,
                ),
                const SizedBox(width: 8),
                XgChoicePill(
                  label: '停止',
                  selected: true,
                  dense: true,
                  onTap: _stopRecord,
                ),
              ] else if (_finalizing)
                Text(
                  '马上就好',
                  style: TextStyle(
                    fontSize: XgTheme.fontLabel,
                    color: XgTheme.textSub,
                  ),
                )
              else ...[
                XgIconButton(
                  icon: _playingVoice
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  tooltip: _playingVoice ? '暂停' : '播放语音便签',
                  size: 40,
                  highlighted: true,
                  onPressed: _togglePlay,
                ),
                const SizedBox(width: 6),
                XgIconButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: '删除语音便签',
                  size: 40,
                  onPressed: _discardVoice,
                ),
              ],
            ],
          ),
          if (live) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: XgTheme.chipBg,
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                border: Border.all(color: XgTheme.cardStroke),
              ),
              child: Text(
                _liveTranscript.trim().isNotEmpty
                    ? _liveTranscript.trim()
                    : (_asrError && _asrMessage.isNotEmpty
                        ? _asrMessage
                        : '开口说，文字会跟着声音一点点长出来…'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: XgTheme.fontBody,
                  height: 1.5,
                  color: _asrError && _liveTranscript.trim().isEmpty
                      ? XgTheme.danger
                      : (_liveTranscript.trim().isNotEmpty
                          ? XgTheme.textMain
                          : XgTheme.textSub),
                ),
              ),
            ),
          ] else ...[
            if (_liveTextDone && _liveTranscript.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      size: 14, color: XgTheme.primary),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '已边说边转成文字，光标在正文句尾',
                      style: TextStyle(
                        fontSize: XgTheme.fontLabel,
                        color: XgTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (_asrMessage.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                _asrMessage,
                style: TextStyle(
                  fontSize: XgTheme.fontLabel,
                  height: 1.4,
                  color: XgTheme.textSub,
                ),
              ),
            ],
            const SizedBox(height: 6),
            XgChoicePill(
              key: const ValueKey<String>('editor-transcribe-btn'),
              label: _transcribing
                  ? '正在转成文字…'
                  : (_liveTextDone && _liveTranscript.trim().isNotEmpty
                      ? '重新转成文字'
                      : '转成文字'),
              icon: _transcribing ? null : Icons.subtitles_outlined,
              selected: _transcribing,
              dense: true,
              onTap: _transcribeVoice,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTagsCard() {
    return XgCard(
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(XgTheme.radiusCard),
            onTap: () => setState(() => _showTags = !_showTags),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(Icons.sell_outlined, size: 17, color: XgTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _tags.isEmpty
                          ? '补充：标签（可选）'
                          : '补充：标签（已选 ${_tags.length}）',
                      style: TextStyle(
                        fontSize: XgTheme.fontBody,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textSub,
                      ),
                    ),
                  ),
                  Icon(
                    _showTags
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: XgTheme.textSub,
                  ),
                ],
              ),
            ),
          ),
          if (_showTags) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                '标记「工作 / 睡眠」等场景，洞察页会据此复盘哪些场景常伴随哪些情绪；不填完全不影响使用。',
                style: TextStyle(
                  fontSize: XgTheme.fontLabel,
                  height: 1.5,
                  color: XgTheme.textSub,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in XgConstants.quickTags)
                    XgChoicePill(
                      label: '#$tag',
                      selected: _tags.contains(tag),
                      dense: true,
                      onTap: () => setState(() {
                        if (_tags.contains(tag)) {
                          _tags.remove(tag);
                        } else {
                          _tags.add(tag);
                        }
                      }),
                    ),
                  for (final tag in _tags.where(
                      (t) => !XgConstants.quickTags.contains(t)))
                    InputChip(
                      label: Text('#$tag'),
                      onDeleted: () => setState(() => _tags.remove(tag)),
                      labelStyle: TextStyle(
                        fontSize: XgTheme.fontBodySm,
                        color: XgTheme.primary,
                      ),
                      backgroundColor: XgTheme.primarySoft,
                      side: BorderSide(
                        color: XgTheme.primary.withValues(alpha: 0.2),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customTagCtrl,
                      textInputAction: TextInputAction.done,
                      style: TextStyle(
                        fontSize: XgTheme.fontBody,
                        color: XgTheme.textMain,
                      ),
                      decoration: InputDecoration(
                        hintText: '自定义标签，回车添加',
                        filled: true,
                        fillColor: XgTheme.chipBg,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      onSubmitted: (_) => _addCustomTag(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  XgIconButton(
                    icon: Icons.add_rounded,
                    tooltip: '添加标签',
                    size: 40,
                    onPressed: _addCustomTag,
                  ),
                ],
              ),
            ),
          ],
        ],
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

/// 写作卡右下角圆形麦克风按钮：录音中青绿实心 + 停止图标 + 外圈呼吸脉冲。
class _MicButton extends StatefulWidget {
  final bool recording;
  final bool busy;
  final VoidCallback onTap;

  const _MicButton({
    required this.recording,
    this.busy = false,
    required this.onTap,
  });

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.recording) _pulse.repeat();
  }

  @override
  void didUpdateWidget(covariant _MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recording != oldWidget.recording) {
      if (widget.recording) {
        _pulse.repeat();
      } else {
        _pulse.stop();
        _pulse.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recording = widget.recording;
    final reduced = XgMotion.reduced(context);
    final label = widget.busy
        ? '正在收尾'
        : (recording ? '停止录音' : '录一段语音');
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          key: const ValueKey<String>('editor-mic-btn'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (recording && !reduced)
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) {
                      final t = _pulse.value;
                      return Transform.scale(
                        scale: 1.0 + 0.34 * t,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: XgTheme.primary
                                  .withValues(alpha: (1 - t) * 0.55),
                              width: 1.6,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                AnimatedContainer(
                  duration: XgMotion.duration(context, XgMotion.fast),
                  curve: XgMotion.standard,
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: recording ? null : XgTheme.chipBg,
                    gradient: recording
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: XgTheme.primaryGradient,
                          )
                        : null,
                    border: Border.all(
                      color: recording
                          ? XgTheme.heroBorder
                          : XgTheme.cardStroke,
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: XgTheme.cardShadow,
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Icon(
                    recording ? Icons.stop_rounded : Icons.mic_none_rounded,
                    size: 22,
                    color: recording ? XgTheme.onPrimary : XgTheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 录音中的呼吸小圆点：边说边出字时给一个明确但不刺眼的“正在听”信号。
class _LiveDot extends StatefulWidget {
  final bool active;

  const _LiveDot({required this.active});

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _LiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _c.repeat(reverse: true);
      } else {
        _c.stop();
        _c.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || XgMotion.reduced(context)) {
      return Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: widget.active
              ? XgTheme.danger
              : XgTheme.primary.withValues(alpha: 0.7),
          shape: BoxShape.circle,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return Container(
          width: 10 + 4 * t,
          height: 10 + 4 * t,
          decoration: BoxDecoration(
            color: XgTheme.danger.withValues(alpha: 0.55 + 0.45 * t),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: XgTheme.danger.withValues(alpha: 0.28 * (1 - t)),
                blurRadius: 8,
                spreadRadius: 2,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 边说边出字的音频律动条：5 根小声波跟着节奏起伏。
class _VoiceWave extends StatefulWidget {
  final bool active;

  const _VoiceWave({required this.active});

  @override
  State<_VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<_VoiceWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant _VoiceWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _c.repeat();
      } else {
        _c.stop();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || XgMotion.reduced(context)) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          5,
          (_) => Container(
            width: 3.5,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: XgTheme.primary.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            ),
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (i) {
            final h = 6.0 +
                12.0 *
                    (0.5 +
                        0.5 * math.sin(2 * math.pi * (t + i * 0.17)))
                        .clamp(0.0, 1.0);
            return Container(
              width: 3.5,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: XgTheme.primary.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
              ),
            );
          }),
        );
      },
    );
  }
}

/// 三分钟写作引导（V3.6）：默认折叠，点开只提供三问，
/// 点任一问即插入正文，不强制回答、不打断自由书写。
/// V1.0.2：把「情绪什么时候会浮现」说清楚，并随正文长度实时提示：
/// - 还没写：停 1 秒自动浮现，也可点「写完了」立即查看；
/// - 写了 1–3 个字：至少 4 个字才会触发；
/// - 已满 4 个字：停笔 1 秒自动浮现（输入中会提示马上浮现）。
class _RevealHint extends StatelessWidget {
  final TextEditingController contentCtrl;

  const _RevealHint({required this.contentCtrl});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: contentCtrl,
      builder: (context, value, _) {
        final len = value.text.trim().length;
        final String text;
        final IconData icon;
        if (len == 0) {
          icon = Icons.auto_awesome_outlined;
          text = '停笔 1 秒，情绪会自动浮现；点「写完了」可立即查看';
        } else if (len < 4) {
          icon = Icons.edit_outlined;
          text = '再多写几个字（至少 4 个），情绪就会浮现';
        } else {
          icon = Icons.blur_on_rounded;
          text = '写完停 1 秒，情绪自动浮现；或点「写完了」立即查看';
        }
        return Container(
          key: const ValueKey<String>('editor-reveal-hint'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: XgTheme.chipBg,
            borderRadius: BorderRadius.circular(XgTheme.radiusPill),
            border: Border.all(color: XgTheme.cardStroke),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: XgTheme.primary),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: XgTheme.fontLabel,
                    height: 1.4,
                    color: XgTheme.textSub,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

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
        color: XgTheme.chipBg,
        borderRadius: BorderRadius.circular(XgTheme.radiusButton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(XgTheme.radiusButton),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.help_outline_rounded,
                      size: 16, color: XgTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '不知道写什么？三问引导',
                      style: TextStyle(
                        fontSize: XgTheme.fontBodySm,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.primary,
                      ),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: XgTheme.primary,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                '点一句插进正文，接着写就好，不必全部回答。',
                style: TextStyle(
                  fontSize: XgTheme.fontLabel,
                  color: XgTheme.textSub,
                ),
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
                        Icon(Icons.add_circle_outline_rounded,
                            size: 15, color: XgTheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            prompt,
                            style: TextStyle(
                              fontSize: XgTheme.fontBody,
                              color: XgTheme.textMain,
                            ),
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
