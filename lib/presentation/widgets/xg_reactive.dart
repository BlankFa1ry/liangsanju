import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';

/// V1.1.1 定版动效组件：
/// 1) [XgRippleBurst] 星标涟漪：点选情绪 / 收藏心语时，三圈柔光从图标向外扩散，
///    图标轻轻转过一个角度再回正；700ms 一圈、错峰 220ms，减少动效时静止。
/// 2) [XgPopIn] 错峰弹入：情绪词按顺序上浮 9px + 回弹到 1.06×，
///    只用 TweenAnimationBuilder 延迟区间实现，不创建 Timer，页面销毁即停止。
class XgRippleBurst extends StatefulWidget {
  final Widget child;
  final Color color;
  final int trigger;
  final double dimension;
  final bool enabled;

  const XgRippleBurst({
    super.key,
    required this.child,
    required this.color,
    required this.trigger,
    this.dimension = 44,
    this.enabled = true,
  });

  @override
  State<XgRippleBurst> createState() => _XgRippleBurstState();
}

class _XgRippleBurstState extends State<XgRippleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1140),
  );

  @override
  void initState() {
    super.initState();
    if (widget.trigger > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _play());
    }
  }

  @override
  void didUpdateWidget(covariant XgRippleBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger && widget.trigger > 0) {
      _play();
    }
  }

  void _play() {
    if (!mounted || !widget.enabled || XgMotion.reduced(context)) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = !widget.enabled || XgMotion.reduced(context);
    if (reduced) return widget.child;
    final d = widget.dimension;
    return SizedBox(
      width: d,
      height: d,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _RipplePainter(progress: _c, color: widget.color, d: d),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _c,
            child: widget.child,
            builder: (context, child) {
              final v = _c.value;
              if (v <= 0 || v >= 1) return child ?? const SizedBox.shrink();
              // 0 → 0.7 转出去再回正，幅度很小，只做一次。
              final t = Curves.easeOutCubic.transform((v / 0.72).clamp(0.0, 1.0));
              final sway = math.sin(math.pi * t);
              return Transform.rotate(
                angle: 0.42 * sway,
                child: Transform.scale(
                  scale: 1 + 0.10 * sway,
                  child: child,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  final Animation<double> progress;
  final Color color;
  final double d;

  _RipplePainter({
    required this.progress,
    required this.color,
    required this.d,
  }) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final v = progress.value;
    if (v <= 0 || v >= 1) return;
    final center = Offset(size.width / 2, size.height / 2);
    final totalMs = 1140.0;
    for (var i = 0; i < 3; i++) {
      final local = ((v * totalMs - i * 220) / 700).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final e = Curves.easeOutCubic.transform(local);
      final r = d * 0.22 + d * 0.62 * e;
      final a = (1 - e) * 0.30;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = color.withValues(alpha: a),
      );
      if (i == 0) {
        canvas.drawCircle(
          center,
          r * 0.72,
          Paint()..color = color.withValues(alpha: a * 0.16),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter old) =>
      old.color != color || old.d != d;
}

/// 错峰弹入：总时长 = 延迟 + 360ms，延迟用 Interval 折进曲线，
/// 不产生 Timer；减少动效时直接显示终态。
class XgPopIn extends StatelessWidget {
  final Widget child;
  final int index;
  final int maxOrder;
  final Duration step;
  final Duration duration;
  final double lift;

  const XgPopIn({
    super.key,
    required this.child,
    this.index = 0,
    this.maxOrder = 8,
    this.step = const Duration(milliseconds: 60),
    this.duration = const Duration(milliseconds: 360),
    this.lift = 9,
  });

  @override
  Widget build(BuildContext context) {
    if (XgMotion.reduced(context)) return child;
    final order = index.clamp(0, maxOrder);
    final delay = step * order;
    final total = delay + duration;
    final start = total.inMilliseconds == 0
        ? 0.0
        : delay.inMilliseconds / total.inMilliseconds;
    final curve = Interval(
      start.clamp(0.0, 0.85),
      1.0,
      curve: XgMotion.pressCurve,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: total,
      curve: curve,
      child: child,
      builder: (context, v, child) {
        final fade = v.clamp(0.0, 1.0);
        final scale = v <= 1 ? 0.80 + 0.20 * v : 1.0 + (v - 1) * 0.85;
        return Opacity(
          opacity: fade,
          child: Transform.translate(
            offset: Offset(0, (1 - fade) * lift),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}

/// 按压缩放 + 松手弹簧回位（供自绘圆按钮 / 小图标复用）。
class XgPressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final String? tooltip;

  const XgPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.scaleDown = 0.90,
    this.tooltip,
  });

  @override
  State<XgPressScale> createState() => _XgPressScaleState();
}

class _XgPressScaleState extends State<XgPressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: XgMotion.press,
  );

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _down() {
    if (widget.onTap == null || XgMotion.reduced(context)) return;
    _press.animateTo(1, duration: XgMotion.press, curve: XgMotion.standard);
  }

  void _up(VoidCallback action) {
    if (!XgMotion.reduced(context)) {
      _press.animateWith(
        XgSpring.settle(spring: XgSpring.snap, from: _press.value),
      );
    }
    action();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final tappable = Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _down(),
        onTapCancel: () {
          if (!XgMotion.reduced(context)) {
            _press.animateWith(
              XgSpring.settle(spring: XgSpring.snap, from: _press.value),
            );
          }
        },
        onTapUp: (_) => _up(widget.onTap ?? () {}),
        child: AnimatedBuilder(
          animation: _press,
          child: widget.child,
          builder: (context, child) => Transform.scale(
            scale: 1 - (1 - widget.scaleDown) * _press.value,
            child: child,
          ),
        ),
      ),
    );
    if (!enabled) return widget.child;
    return widget.tooltip == null
        ? tappable
        : Tooltip(message: widget.tooltip!, child: tappable);
  }
}
