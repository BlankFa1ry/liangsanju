import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';

/// V1.0.1 编辑页「涟漪浮现」：
/// 写完并分析后，以写作卡底部为圆心先荡开一圈极淡的青绿涟漪，
/// 随后整体心情、大方向、细项情绪像水纹一样逐层从下往上浮现。
/// 只播一次；系统开启「减少动态效果」时直接显示终态。
class XgRippleReveal extends StatefulWidget {
  final List<Widget> children;
  final bool animate;
  final bool showRings;

  const XgRippleReveal({
    super.key,
    required this.children,
    this.animate = true,
    this.showRings = true,
  });

  @override
  State<XgRippleReveal> createState() => _XgRippleRevealState();
}

class _XgRippleRevealState extends State<XgRippleReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (XgMotion.reduced(context)) {
          _c.value = 1;
        } else {
          _c.forward(from: 0);
        }
      });
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = XgMotion.reduced(context) || !widget.animate;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (!reduced && widget.showRings)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  painter: _RippleRingPainter(
                    progress: _c.value,
                    color: XgTheme.primary,
                  ),
                ),
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < widget.children.length; i++)
              _RevealLayer(
                controller: _c,
                index: i,
                reduced: reduced,
                child: widget.children[i],
              ),
          ],
        ),
      ],
    );
  }
}

class _RevealLayer extends StatelessWidget {
  final AnimationController controller;
  final int index;
  final bool reduced;
  final Widget child;

  const _RevealLayer({
    required this.controller,
    required this.index,
    required this.reduced,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (reduced) return child;
    final start = math.min(0.08 + index * 0.14, 0.66);
    final end = math.min(start + 0.34, 1.0);
    final anim = CurvedAnimation(
      parent: controller,
      curve: Interval(start, end, curve: XgMotion.standard),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (context, child) {
        final t = anim.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 16),
            child: Transform.scale(
              scale: 0.96 + 0.04 * t,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// 从底部中点向外扩散的三圈淡青绿涟漪，1 秒内渐隐。
class _RippleRingPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _RippleRingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width / 2, size.height);
    final maxR = math.max(size.width, size.height) * 0.92;
    for (var i = 0; i < 3; i++) {
      final delay = i * 0.12;
      final p = ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final eased = Curves.easeOutCubic.transform(p);
      final r = 18 + maxR * eased;
      final alpha = (1 - eased) * 0.26;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RippleRingPainter old) =>
      old.progress != progress || old.color != color;
}
