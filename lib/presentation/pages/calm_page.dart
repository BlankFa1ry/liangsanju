import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/emotion_model.dart';
import '../../core/motion.dart';
import '../../core/regulation.dart';
import '../../core/theme.dart';
import '../providers.dart';
import 'editor_page.dart';

/// 情绪急救箱（V3.2）：按当前情绪坐标推荐的即时调节练习。
/// 完全本地、无计时上传，定位为自我照顾工具而非诊疗。
class CalmPage extends StatefulWidget {
  const CalmPage({super.key});

  @override
  State<CalmPage> createState() => _CalmPageState();
}

class _CalmPageState extends State<CalmPage> {
  String? _activeKey;

  @override
  Widget build(BuildContext context) {
    final active = _activeKey == null
        ? null
        : RegulationCatalog.byKey(_activeKey!);
    if (active != null) {
      return _ExerciseSession(
        exercise: active,
        onBack: () => setState(() => _activeKey = null),
      );
    }
    return _CalmHome(onSelect: (key) => setState(() => _activeKey = key));
  }
}

class _CalmHome extends StatelessWidget {
  final ValueChanged<String> onSelect;

  const _CalmHome({required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        final latest = state.diaries.isEmpty ? null : state.diaries.first;
        final valence = latest?.valence ??
            EmotionCatalog.valenceFromMood(latest?.moodScore ?? 3);
        final arousal = latest?.arousal ?? 45;
        final rec = RegulationCatalog.recommend(
          valence: valence,
          arousal: arousal,
        );
        final recommended = RegulationCatalog.byKey(rec.key);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: BoxDecoration(
                color: XgTheme.primarySoft,
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: XgTheme.primary.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.spa_outlined,
                          size: 18, color: XgTheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        latest == null ? '此刻推荐' : '按最近一篇心情推荐',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    recommended?.title ?? '4-7-8 放松呼吸',
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    rec.reason,
                    style: const TextStyle(
                        fontSize: 12, height: 1.6, color: XgTheme.textSub),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => onSelect(rec.key),
                    icon: const Icon(Icons.play_arrow, size: 17),
                    label: const Text('现在开始', style: TextStyle(fontSize: 13)),
                    style: FilledButton.styleFrom(
                      backgroundColor: XgTheme.primary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '全部练习',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain),
            ),
            const SizedBox(height: 10),
            for (final ex in RegulationCatalog.exercises) ...[
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelect(ex.key),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: XgTheme.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            ex.isTimed
                                ? Icons.air_outlined
                                : Icons.catching_pokemon_outlined,
                            size: 20,
                            color: XgTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.title,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: XgTheme.textMain),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${ex.subtitle} · ${ex.tag}',
                                style: const TextStyle(
                                    fontSize: 11, color: XgTheme.textSub),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right,
                            size: 18, color: XgTheme.textSub),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text(
                '这些练习用于日常自我照顾，不替代专业诊疗。'
                '如果呼吸时感到不适，随时停下、恢复自然呼吸即可。',
                style: TextStyle(fontSize: 11, height: 1.6, color: XgTheme.textSub),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ExerciseSession extends StatefulWidget {
  final RegulationExercise exercise;
  final VoidCallback onBack;

  const _ExerciseSession({
    required this.exercise,
    required this.onBack,
  });

  @override
  State<_ExerciseSession> createState() => _ExerciseSessionState();
}

class _ExerciseSessionState extends State<_ExerciseSession> {
  Timer? _timer;
  int _elapsed = 0;
  bool _paused = false;
  final Set<int> _checked = {};

  @override
  void initState() {
    super.initState();
    if (widget.exercise.isTimed) _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused) return;
      final total = widget.exercise.breathing?.totalSeconds ?? 0;
      if (_elapsed >= total) {
        _timer?.cancel();
        return;
      }
      setState(() => _elapsed++);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    final done = ex.isTimed
        ? _elapsed >= (ex.breathing?.totalSeconds ?? 0)
        : _checked.length >= ex.checklist.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(ex.title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Text(
              ex.psychology,
              style: const TextStyle(
                  fontSize: 12, height: 1.6, color: XgTheme.textSub),
            ),
            const SizedBox(height: 20),
            if (ex.breathing != null) _BreathingView(
              pattern: ex.breathing!,
              elapsed: _elapsed,
              paused: _paused,
              onTogglePause: () => setState(() => _paused = !_paused),
              onRestart: () => setState(() {
                _elapsed = 0;
                _paused = false;
                _startTimer();
              }),
            ) else _GroundingView(
              checklist: ex.checklist,
              hint: ex.stepHint,
              checked: _checked,
              onToggle: (i) => setState(() {
                if (_checked.contains(i)) {
                  _checked.remove(i);
                } else {
                  _checked.add(i);
                }
              }),
            ),
            if (done) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: XgTheme.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '做完了，谢谢你花这几分钟照顾自己。',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: XgTheme.textMain),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '不必立刻变好，只要比刚才松一点点就够了。',
                      style: TextStyle(fontSize: 12, color: XgTheme.textSub),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        XgPageRoute(
                          builder: (_) => const EditorPage(),
                        ),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('记下此刻', style: TextStyle(fontSize: 13)),
                      style: FilledButton.styleFrom(
                        backgroundColor: XgTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BreathingView extends StatelessWidget {
  final BreathingPattern pattern;
  final int elapsed;
  final bool paused;
  final VoidCallback onTogglePause;
  final VoidCallback onRestart;

  const _BreathingView({
    required this.pattern,
    required this.elapsed,
    required this.paused,
    required this.onTogglePause,
    required this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    final st = BreathTimeline.at(pattern, elapsed);
    // 吸气扩张、呼气收缩、屏息保持，视觉节律与呼吸相位一致
    final scale = st.finished
        ? 0.86
        : st.phase.key == 'inhale'
            ? 0.82 + 0.26 * st.phaseProgress
            : st.phase.key == 'exhale'
                ? 1.08 - 0.26 * st.phaseProgress
                : st.phaseIndex == 1
                    ? 1.08
                    : 0.82;

    return Column(
      children: [
        SizedBox(
          height: 240,
          child: Center(
            child: AnimatedScale(
              scale: scale,
              duration: XgMotion.breathingOf(context),
              curve: XgMotion.breath,
              child: Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: XgTheme.primary.withValues(alpha: 0.16),
                  border: Border.all(
                    color: XgTheme.primary.withValues(alpha: 0.55),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        st.finished ? '完成' : st.phase.label,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.primary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        st.finished
                            ? '${pattern.rounds} 轮结束'
                            : '${st.remainingSeconds} 秒',
                        style: const TextStyle(
                            fontSize: 13, color: XgTheme.textSub),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Text(
          st.finished
              ? '慢慢回到自然呼吸'
              : '第 ${st.round} / ${st.totalRounds} 轮 · ${pattern.subtitle}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: XgTheme.textSub),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: onTogglePause,
              icon: Icon(paused ? Icons.play_arrow : Icons.pause, size: 16),
              label: Text(paused ? '继续' : '暂停',
                  style: const TextStyle(fontSize: 12)),
            ),
            const SizedBox(width: 12),
            TextButton.icon(
              onPressed: onRestart,
              icon: const Icon(Icons.restart_alt, size: 16),
              label: const Text('重新开始', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ],
    );
  }
}

class _GroundingView extends StatelessWidget {
  final List<String> checklist;
  final String hint;
  final Set<int> checked;
  final ValueChanged<int> onToggle;

  const _GroundingView({
    required this.checklist,
    required this.hint,
    required this.checked,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(hint,
            style: const TextStyle(fontSize: 12, color: XgTheme.textSub)),
        const SizedBox(height: 10),
        for (var i = 0; i < checklist.length; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onToggle(i),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      checked.contains(i)
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: checked.contains(i)
                          ? XgTheme.primary
                          : XgTheme.textSub,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        checklist[i],
                        style: TextStyle(
                          fontSize: 13,
                          color: checked.contains(i)
                              ? XgTheme.textSub
                              : XgTheme.textMain,
                          decoration: checked.contains(i)
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text('已完成 ${checked.length} / ${checklist.length}',
            style: const TextStyle(fontSize: 11, color: XgTheme.primary)),
      ],
    );
  }
}
