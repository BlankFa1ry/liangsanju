import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/local_emotion.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/xg_vectors.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import 'xg_button.dart';
import 'xg_star_icon.dart';

/// 3 秒快记（V1.0 M2 · 只加 UI 层，不改引擎）：
/// 只点一个情绪词也能保存；保存只调用现有 AppState.saveDiary + LocalEmotion.estimate。
/// 作为容器变换路由（XgMorphRoute）的页面：从今日卡位置展开、关闭时收回。
class QuickNoteSheet extends StatefulWidget {
  const QuickNoteSheet({super.key});

  @override
  State<QuickNoteSheet> createState() => _QuickNoteSheetState();
}

class _QuickNoteSheetState extends State<QuickNoteSheet> {
  static const List<(String, int)> _words = [
    ('平静', 3),
    ('开心', 5),
    ('放松', 4),
    ('疲惫', 2),
    ('焦虑', 2),
    ('有点难过', 1),
    ('感恩', 4),
    ('期待', 4),
  ];

  final TextEditingController _ctrl = TextEditingController();
  int? _picked;
  bool _saving = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_picked == null || _saving) return;
    final word = _words[_picked!].$1;
    final score = _words[_picked!].$2;
    final text = _ctrl.text.trim();
    final content = text.isEmpty ? word : text;
    setState(() => _saving = true);
    final state = context.read<AppState>();
    try {
      final inferred = LocalEmotion.estimate(
        content,
        'quick-${DateTime.now().millisecondsSinceEpoch}',
        moodScore: score,
      );
      final saved = await state.saveDiary(
        content: content,
        moodScore: score,
        tags: const [],
        emotions: inferred.emotions.take(3).toList(),
        valence: inferred.valence,
        arousal: inferred.arousal,
      );
      if (!mounted) return;
      Navigator.of(context).pop<Diary>(saved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // 点空白处收起（不算保存）
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: const SizedBox.expand(),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Material(
                color: XgTheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(XgTheme.radiusSheet),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: XgTheme.divider,
                              borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '现在是什么感觉？',
                          style: TextStyle(
                            fontSize: XgTheme.fontSectionTitle,
                            fontWeight: FontWeight.w700,
                            color: XgTheme.textMain,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '点一个词就能记下',
                          style: TextStyle(
                            fontSize: XgTheme.fontLabel,
                            color: XgTheme.textSub,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _words.length; i++)
                              _MoodChip(
                                key: ValueKey<String>('quick-word-$i'),
                                label: _words[i].$1,
                                selected: _picked == i,
                                onTap: () => setState(() => _picked = i),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _ctrl,
                          minLines: 1,
                          maxLines: 2,
                          textInputAction: TextInputAction.done,
                          style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            color: XgTheme.textMain,
                          ),
                          decoration: const InputDecoration(
                            hintText: '想说点什么，可以留空',
                          ),
                        ),
                        const SizedBox(height: 14),
                        XgButton(
                          key: const ValueKey<String>('quick-save'),
                          label: _saving ? '正在记下…' : '记下',
                          expand: true,
                          height: 52,
                          onPressed: (_picked == null || _saving) ? null : _save,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 情绪词胶囊：选中时弹一下（1.0→1.06→1.0，easeOutBack）+ 外轮廓走一圈（V3 矢量描边）。
class _MoodChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MoodChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_MoodChip> createState() => _MoodChipState();
}

class _MoodChipState extends State<_MoodChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _outline = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void didUpdateWidget(covariant _MoodChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected && !XgMotion.reduced(context)) {
      _outline.forward(from: 0);
    }
    if (!widget.selected) _outline.value = 0;
  }

  @override
  void dispose() {
    _outline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final chip = CustomPaint(
      foregroundPainter: selected
          ? _OutlineSweepPainter(t: _outline, color: XgTheme.primary)
          : null,
      child: AnimatedContainer(
        duration: XgMotion.duration(context, XgMotion.fast),
        curve: XgMotion.standard,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? XgTheme.primarySoft : XgTheme.surface,
          borderRadius: BorderRadius.circular(XgTheme.radiusPill),
          border: Border.all(
            color: selected
                ? XgTheme.primary.withValues(alpha: 0.55)
                : XgTheme.divider,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            fontSize: XgTheme.fontBody,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? XgTheme.primary : XgTheme.textMain,
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: selected && !XgMotion.reduced(context)
            ? TweenAnimationBuilder<double>(
                key: ValueKey<bool>(selected),
                tween: Tween<double>(begin: 0.0, end: 1.0),
                duration: XgMotion.popMicro,
                curve: XgMotion.popCurve,
                builder: (context, t, child) => Transform.scale(
                  scale: 0.96 + 0.04 * t,
                  child: child,
                ),
                child: chip,
              )
            : chip,
      ),
    );
  }
}

/// 胶囊外轮廓从顶部起沿四个圆角走完一圈（PathMetric 提取）。
class _OutlineSweepPainter extends CustomPainter {
  final Animation<double> t;
  final Color color;

  _OutlineSweepPainter({required this.t, required this.color})
      : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v <= 0 || v >= 1) return;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.9 * (1 - 0.4 * v));
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * Curves.easeOutCubic.transform(v)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _OutlineSweepPainter old) =>
      old.color != color;
}

/// 写后小庆祝（L2）：星的三段生长 + 光晕 + 纸屑，整段约 1.05s 自动结束。
/// 系统开启「减少动效」时：直接显示静态点亮星与文案，约 300ms 后关闭。
Future<void> showXgCelebration(BuildContext context) async {
  final reduced = XgMotion.reduced(context);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: '写后小庆祝',
    barrierColor: Colors.transparent,
    transitionDuration: XgMotion.duration(context, XgMotion.fast),
    pageBuilder: (ctx, a1, a2) =>
        _CelebrationView(reduced: reduced),
    transitionBuilder: (ctx, anim, a2, child) =>
        FadeTransition(opacity: anim, child: child),
  );
}

class _CelebrationView extends StatefulWidget {
  final bool reduced;

  const _CelebrationView({required this.reduced});

  @override
  State<_CelebrationView> createState() => _CelebrationViewState();
}

class _CelebrationViewState extends State<_CelebrationView> {
  @override
  void initState() {
    super.initState();
    final hold = widget.reduced
        ? const Duration(milliseconds: 500)
        : const Duration(milliseconds: 1050);
    Future<void>.delayed(hold, () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = [
      XgTheme.accentGold,
      XgTheme.primary,
      XgTheme.accentAmber,
    ];
    return Material(
      color: Colors.transparent,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (!widget.reduced)
              Positioned(
                top: -60,
                child: XgConfetti(
                  width: 340,
                  height: 340,
                  colors: colors,
                  count: 14,
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                XgStarBurst(
                  size: 104,
                  color: XgTheme.accentGold,
                  glowColor: XgTheme.accentGold,
                  animate: !widget.reduced,
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: XgTheme.surface,
                    borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                    border: Border.all(color: XgTheme.divider),
                  ),
                  child: Text(
                    '记下了，今天来过',
                    style: TextStyle(
                      fontSize: XgTheme.fontBody,
                      fontWeight: FontWeight.w600,
                      color: XgTheme.textMain,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 第 7 / 30 / 100 天里程碑：本地只弹一次；纪念卡 = 金底 + 烫金大星 + 一句原文 + 收下。
Future<void> maybeShowMilestone(
  BuildContext context,
  AppState state, {
  required Diary saved,
}) async {
  final streak = state.streakDays;
  if (streak != 7 && streak != 30 && streak != 100) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final key = 'xg_milestone_shown_$streak';
    if (prefs.getBool(key) == true) return;
    await prefs.setBool(key, true);
  } catch (_) {
    // 偏好读取失败不阻断庆祝
  }
  if (!context.mounted) return;
  await showXgMilestoneCard(
    context,
    streak: streak,
    quote: saved.content.trim(),
  );
}

/// 里程碑纪念卡（可被首页/测试直接调用）。
Future<void> showXgMilestoneCard(
  BuildContext context, {
  required int streak,
  required String quote,
}) {
  final reduced = XgMotion.reduced(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: '连续记录里程碑',
    barrierColor: Colors.black.withValues(alpha: 0.35),
    transitionDuration: XgMotion.duration(context, XgMotion.slow),
    pageBuilder: (ctx, a1, a2) => _MilestoneView(
      streak: streak,
      quote: quote,
      reduced: reduced,
    ),
    transitionBuilder: (ctx, anim, a2, child) {
      if (reduced) return FadeTransition(opacity: anim, child: child);
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _MilestoneView extends StatelessWidget {
  final int streak;
  final String quote;
  final bool reduced;

  const _MilestoneView({
    required this.streak,
    required this.quote,
    required this.reduced,
  });

  @override
  Widget build(BuildContext context) {
    final short = quote.length > 44 ? '${quote.substring(0, 44)}…' : quote;
    return Material(
      color: Colors.transparent,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (!reduced)
              XgSparkleRadial(size: 300, color: XgTheme.accentGold),
            Container(
              width: math.min(MediaQuery.sizeOf(context).width - 64, 320.0),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
              decoration: BoxDecoration(
                color: XgTheme.accentGoldSoft,
                borderRadius: BorderRadius.circular(XgTheme.radiusSheet),
                border: Border.all(
                  color: XgTheme.accentGold.withValues(alpha: 0.30),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  XgStarIcon(size: 48, color: XgTheme.accentGold, filled: true),
                  const SizedBox(height: 10),
                  Text(
                    '第 $streak 天',
                    key: const ValueKey<String>('milestone-days'),
                    style: TextStyle(
                      fontSize: XgTheme.fontBigNumber,
                      fontWeight: FontWeight.w700,
                      color: XgTheme.accentGoldText,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '第 $streak 天的你写过：',
                    style: TextStyle(
                      fontSize: XgTheme.fontLabel,
                      color: XgTheme.accentGoldText.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    short.isEmpty ? '今天来过。' : short,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: XgTheme.fontBodyLg,
                      height: 1.55,
                      color: XgTheme.textMain,
                    ),
                  ),
                  const SizedBox(height: 18),
                  XgButton(
                    label: '收下',
                    expand: true,
                    height: 50,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '这是你自己的记录，不排名也不比较',
                    style: TextStyle(
                      fontSize: XgTheme.fontCaption,
                      color: XgTheme.textSub,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
