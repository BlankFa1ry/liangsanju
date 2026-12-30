import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/motion.dart';
import '../../core/regulation.dart';
import '../../core/self_care.dart';
import '../../core/theme.dart';
import '../../data/exercise_feedback.dart';
import '../providers.dart';
import 'editor_page.dart';

/// 情绪急救箱（V3.2，V3.3.2 动效，V3.6「此刻三步」与「我的有效工具」）：
/// 完全本地、无计时上传，定位为自我照顾工具而非诊疗。
class CalmPage extends StatefulWidget {
  const CalmPage({super.key});

  @override
  State<CalmPage> createState() => _CalmPageState();
}

class _CalmPageState extends State<CalmPage> {
  String? _activeKey;
  ExerciseFeedback _feedback = const ExerciseFeedback();

  @override
  void initState() {
    super.initState();
    ExerciseFeedback.load().then((f) {
      if (mounted) setState(() => _feedback = f);
    });
  }

  Future<void> _recordFeedback(String key, bool helpful) async {
    final next = await _feedback.record(key, markedHelpful: helpful);
    if (mounted) setState(() => _feedback = next);
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeKey == null
        ? null
        : RegulationCatalog.byKey(_activeKey!);
    return AnimatedSwitcher(
      duration: XgMotion.duration(context, XgMotion.normal),
      switchInCurve: XgMotion.standard,
      switchOutCurve: XgMotion.standard,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: active != null
          ? _ExerciseSession(
              key: ValueKey<String>(active.key),
              exercise: active,
              onBack: () => setState(() => _activeKey = null),
              onFeedback: (helpful) => _recordFeedback(active.key, helpful),
            )
          : _CalmHome(
              key: const ValueKey<String>('calm-home'),
              feedback: _feedback,
              onSelect: (key) => setState(() => _activeKey = key),
            ),
    );
  }
}

class _CalmHome extends StatelessWidget {
  final ExerciseFeedback feedback;
  final ValueChanged<String> onSelect;

  const _CalmHome({
    super.key,
    required this.feedback,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        final latest = state.diaries.isEmpty ? null : state.diaries.first;
        final steps = SelfCare.threeSteps(latest);
        final ranked = SelfCare.rankExercises(
          RegulationCatalog.exercises,
          feedback.helpful,
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            XgEntrance(
              order: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                decoration: BoxDecoration(
                  color: XgTheme.primarySoft,
                  borderRadius: BorderRadius.circular(XgTheme.radiusCard),
                  border: Border.all(
                      color: XgTheme.primary.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.spa_outlined,
                            size: 18, color: XgTheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          latest == null
                              ? '此刻三步 · 先陪陪身体'
                              : '此刻三步 · 按最近一篇心情',
                          style: TextStyle(
                              fontSize: XgTheme.fontBody,
                              fontWeight: FontWeight.w600,
                              color: XgTheme.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _StepLine(
                      index: '①',
                      label: '先让身体松一点',
                      content: steps.exerciseTitle,
                      hint: steps.reason,
                    ),
                    const SizedBox(height: 10),
                    _StepLine(
                      index: '②',
                      label: '给这份感受一点空间',
                      content: steps.empathy,
                    ),
                    const SizedBox(height: 10),
                    _StepLine(
                      index: '③',
                      label: '记下此刻',
                      content: '练习结束后，随手写下两三句就好，不必写得完整。',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => onSelect(steps.exerciseKey),
                      icon: const Icon(Icons.play_arrow, size: 17),
                      label: const Text('现在开始', style: TextStyle(fontSize: XgTheme.fontBody)),
                      style: FilledButton.styleFrom(
                        backgroundColor: XgTheme.primary,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            XgEntrance(
              order: 1,
              child: Text(
                '我的练习工具',
                style: TextStyle(
                    fontSize: XgTheme.fontSectionTitle,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain),
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < ranked.length; i++)
              XgEntrance(
                order: i + 2,
                child: _ExerciseCard(
                  exercise: ranked[i],
                  badge: SelfCare.toolBadge(
                    ranked[i].key,
                    feedback.helpful,
                    feedback.used,
                  ),
                  onTap: () => onSelect(ranked[i].key),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text(
                '这些练习用于日常自我照顾，不替代专业诊疗。'
                '如果呼吸时感到不适，随时停下、恢复自然呼吸即可。',
                style:
                    TextStyle(fontSize: XgTheme.fontLabel, height: 1.6, color: XgTheme.textSub),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '如果此刻很难撑住，请尽快联系身边信任的人，'
                '或拨打 ${XgConstants.crisisHotline} 获得专业支持。',
                style: TextStyle(
                    fontSize: XgTheme.fontLabel, height: 1.6, color: XgTheme.textSub),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StepLine extends StatelessWidget {
  final String index;
  final String label;
  final String content;
  final String? hint;

  const _StepLine({
    required this.index,
    required this.label,
    required this.content,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(index,
            style: TextStyle(
                fontSize: XgTheme.fontBody, fontWeight: FontWeight.w600, color: XgTheme.primary)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: XgTheme.fontLabel,
                      fontWeight: FontWeight.w600,
                      color: XgTheme.primary)),
              const SizedBox(height: 2),
              Text(content,
                  style: TextStyle(
                      fontSize: XgTheme.fontBody, height: 1.5, color: XgTheme.textMain)),
              if (hint != null && hint!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(hint!,
                    style: TextStyle(
                        fontSize: XgTheme.fontLabel, height: 1.5, color: XgTheme.textSub)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ExerciseCard extends StatefulWidget {
  final RegulationExercise exercise;
  final String? badge;
  final VoidCallback onTap;

  const _ExerciseCard({
    required this.exercise,
    this.badge,
    required this.onTap,
  });

  @override
  State<_ExerciseCard> createState() => _ExerciseCardState();
}

class _ExerciseCardState extends State<_ExerciseCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: XgMotion.duration(context, XgMotion.fast),
      curve: XgMotion.standard,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: XgTheme.primarySoft,
                    borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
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
                        style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.textMain),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${ex.subtitle} · ${ex.tag}',
                        style: TextStyle(
                            fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                      ),
                      if (widget.badge != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          widget.badge!,
                          style: TextStyle(
                              fontSize: XgTheme.fontCaption,
                              fontWeight: FontWeight.w600,
                              color: XgTheme.primary),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    size: 18, color: XgTheme.textSub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseSession extends StatefulWidget {
  final RegulationExercise exercise;
  final VoidCallback onBack;
  final ValueChanged<bool> onFeedback;

  const _ExerciseSession({
    super.key,
    required this.exercise,
    required this.onBack,
    required this.onFeedback,
  });

  @override
  State<_ExerciseSession> createState() => _ExerciseSessionState();
}

class _ExerciseSessionState extends State<_ExerciseSession> {
  Timer? _timer;
  int _elapsed = 0;
  bool _paused = false;
  bool _feedbackGiven = false;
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
              style: TextStyle(
                  fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
            ),
            const SizedBox(height: 20),
            if (ex.breathing != null)
              _BreathingView(
                pattern: ex.breathing!,
                elapsed: _elapsed,
                paused: _paused,
                onTogglePause: () => setState(() => _paused = !_paused),
                onRestart: () => setState(() {
                  _elapsed = 0;
                  _paused = false;
                  _startTimer();
                }),
              )
            else
              _GroundingView(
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
              XgEntrance(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: XgTheme.primarySoft,
                    borderRadius: BorderRadius.circular(XgTheme.radiusButton),
                    border: Border.all(
                        color: XgTheme.primary.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '做完了，谢谢你花这几分钟照顾自己。',
                        style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.textMain),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '不必立刻变好，只要比刚才松一点点就够了。',
                        style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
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
                        label:
                            const Text('记下此刻', style: TextStyle(fontSize: XgTheme.fontBody)),
                        style: FilledButton.styleFrom(
                          backgroundColor: XgTheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_feedbackGiven)
                        Text(
                          '已记下，下次会优先推荐你觉得有用的练习。',
                          style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.primary),
                        )
                      else ...[
                        Text(
                          '这个练习对你有帮助吗？只记在本机，不打分。',
                          style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            OutlinedButton(
                              onPressed: () {
                                setState(() => _feedbackGiven = true);
                                widget.onFeedback(true);
                              },
                              child: const Text('对我有用',
                                  style: TextStyle(fontSize: XgTheme.fontBody)),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () {
                                setState(() => _feedbackGiven = true);
                                widget.onFeedback(false);
                              },
                              child: const Text('先不用',
                                  style: TextStyle(fontSize: XgTheme.fontBody)),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 呼吸引导：三层错相涟漪光晕 + 相位缩放呼吸球 + 相位文字淡切 + 进度条。
class _BreathingView extends StatefulWidget {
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
  State<_BreathingView> createState() => _BreathingViewState();
}

class _BreathingViewState extends State<_BreathingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: XgMotion.ripple,
  )..repeat();

  @override
  void didUpdateWidget(_BreathingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paused != oldWidget.paused) {
      if (widget.paused) {
        _ripple.stop();
      } else {
        _ripple.repeat();
      }
    }
  }

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = BreathTimeline.at(widget.pattern, widget.elapsed);
    final reduced = MediaQuery.disableAnimationsOf(context);
    _ripple.duration = reduced ? const Duration(seconds: 8) : XgMotion.ripple;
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
    final total = widget.pattern.totalSeconds;
    final progress =
        total <= 0 ? 0.0 : (widget.elapsed / total).clamp(0.0, 1.0);

    return Column(
      children: [
        SizedBox(
          height: 240,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 三层错相扩散的柔光涟漪，独立于计时器持续呼吸
                for (var i = 0; i < 3; i++)
                  AnimatedBuilder(
                    animation: _ripple,
                    builder: (_, _) {
                      final phase = (_ripple.value + i / 3) % 1.0;
                      final alpha = (1 - phase) * (reduced ? 0.10 : 0.24);
                      return Transform.scale(
                        scale: 0.85 + phase * 0.85,
                        child: Container(
                          width: 168,
                          height: 168,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: XgTheme.primary.withValues(alpha: alpha * 0.3),
                            border: Border.all(
                              color: XgTheme.primary.withValues(alpha: alpha),
                              width: 1.5,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                AnimatedScale(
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
                      boxShadow: [
                        BoxShadow(
                          color: XgTheme.primary.withValues(alpha: 0.12),
                          blurRadius: 24,
                          spreadRadius: 6,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedSwitcher(
                            duration: XgMotion.duration(context, XgMotion.fast),
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: ScaleTransition(
                                scale: Tween<double>(begin: 0.85, end: 1.0)
                                    .animate(anim),
                                child: child,
                              ),
                            ),
                            child: Text(
                              st.finished ? '完成' : st.phase.label,
                              key: ValueKey<String>(
                                  st.finished ? 'done' : st.phase.key),
                              style: TextStyle(
                                  fontSize: XgTheme.fontPageTitle,
                                  fontWeight: FontWeight.w600,
                                  color: XgTheme.primary),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            st.finished
                                ? '${widget.pattern.rounds} 轮结束'
                                : '${st.remainingSeconds} 秒',
                            style: TextStyle(
                                fontSize: XgTheme.fontBody, color: XgTheme.textSub),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(XgTheme.radiusPill),
            child: Container(
              height: 5,
              color: XgTheme.divider,
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: XgMotion.duration(context, XgMotion.fast),
                curve: XgMotion.standard,
                width: (MediaQuery.sizeOf(context).width - 88) * progress,
                height: 5,
                decoration: BoxDecoration(
                  color: XgTheme.primary,
                  borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          st.finished
              ? '慢慢回到自然呼吸'
              : '第 ${st.round} / ${st.totalRounds} 轮 · ${widget.pattern.subtitle}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: widget.onTogglePause,
              icon: Icon(widget.paused ? Icons.play_arrow : Icons.pause,
                  size: 16),
              label: Text(widget.paused ? '继续' : '暂停',
                  style: const TextStyle(fontSize: XgTheme.fontBody)),
            ),
            const SizedBox(width: 12),
            TextButton.icon(
              onPressed: widget.onRestart,
              icon: const Icon(Icons.restart_alt, size: 16),
              label: const Text('重新开始', style: TextStyle(fontSize: XgTheme.fontBody)),
            ),
          ],
        ),
      ],
    );
  }
}

/// 5-4-3-2-1 着陆：逐项勾选带图标切换、底色过渡与进度条反馈。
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
    final duration = XgMotion.duration(context, XgMotion.fast);
    final progress = checklist.isEmpty ? 0.0 : checked.length / checklist.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(hint,
            style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub)),
        const SizedBox(height: 10),
        for (var i = 0; i < checklist.length; i++)
          AnimatedContainer(
            duration: duration,
            curve: XgMotion.standard,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: checked.contains(i)
                  ? XgTheme.primarySoft
                  : XgTheme.surface,
              borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
              border: Border.all(
                color: checked.contains(i)
                    ? XgTheme.primary.withValues(alpha: 0.35)
                    : XgTheme.divider,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
              onTap: () => onToggle(i),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    AnimatedSwitcher(
                      duration: duration,
                      transitionBuilder: (child, anim) => ScaleTransition(
                        scale: anim,
                        child: child,
                      ),
                      child: Icon(
                        checked.contains(i)
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        key: ValueKey<bool>(checked.contains(i)),
                        size: 20,
                        color: checked.contains(i)
                            ? XgTheme.primary
                            : XgTheme.textSub,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnimatedDefaultTextStyle(
                        duration: duration,
                        style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          color: checked.contains(i)
                              ? XgTheme.textSub
                              : XgTheme.textMain,
                          decoration: checked.contains(i)
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                        child: Text(checklist[i]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(XgTheme.radiusPill),
          child: Container(
            height: 5,
            color: XgTheme.divider,
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: XgMotion.duration(context, XgMotion.normal),
              curve: XgMotion.standard,
              width: (MediaQuery.sizeOf(context).width - 80) * progress,
              height: 5,
              color: XgTheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text('已完成 ${checked.length} / ${checklist.length}',
            style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.primary)),
      ],
    );
  }
}
