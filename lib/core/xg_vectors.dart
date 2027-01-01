import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// 两三句矢量动效工具库（V1.0 流体动效 v3）。
/// 全部用 Canvas + Path 绘制：不新增字体、图片、Lottie/Rive、第三方依赖。
/// 性能约定：Path/Paint 预计算并复用；绘制时用 Animation 作为 repaint listenable；
/// 不使用 MaskFilter.blur 与大面积 saveLayer，柔光用多层半透明圆叠出。

/// 四角星路径（与 XgStarIcon / N4 图标同源）。
Path xgStarPath(
  Offset center,
  double outer, {
  double innerRatio = 0.30,
  double rotation = -math.pi / 2,
}) {
  final inner = outer * innerRatio;
  final path = Path();
  const quarter = math.pi / 2;
  for (var i = 0; i < 4; i++) {
    final angle = rotation + i * quarter;
    final tip = Offset(
      center.dx + math.cos(angle) * outer,
      center.dy + math.sin(angle) * outer,
    );
    final valleyAngle = angle + quarter / 2;
    final valley = Offset(
      center.dx + math.cos(valleyAngle) * inner,
      center.dy + math.sin(valleyAngle) * inner,
    );
    final nextAngle = angle + quarter;
    final nextTip = Offset(
      center.dx + math.cos(nextAngle) * outer,
      center.dy + math.sin(nextAngle) * outer,
    );
    if (i == 0) path.moveTo(tip.dx, tip.dy);
    path.quadraticBezierTo(valley.dx, valley.dy, nextTip.dx, nextTip.dy);
  }
  path.close();
  return path;
}

double _clamp01(double v) => v.clamp(0.0, 1.0).toDouble();

double _seg(double t, double a, double b) => _clamp01((t - a) / (b - a));

/// 写后庆祝星：三段矢量生命（描边沿路径生长 → 金色从中心涨满 → 光晕外扩）。
/// 只播放一次；[animate] 为 false（减少动效）时直接显示终态。
class XgStarBurst extends StatefulWidget {
  final double size;
  final Color color;
  final Color glowColor;
  final Duration duration;
  final bool animate;
  final VoidCallback? onCompleted;

  const XgStarBurst({
    super.key,
    this.size = 72,
    required this.color,
    required this.glowColor,
    this.duration = const Duration(milliseconds: 900),
    this.animate = true,
    this.onCompleted,
  });

  @override
  State<XgStarBurst> createState() => _XgStarBurstState();
}

class _XgStarBurstState extends State<XgStarBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onCompleted?.call();
    });
    if (widget.animate) {
      _c.forward();
    } else {
      _c.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onCompleted?.call();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _StarBurstPainter(
          t: _c,
          color: widget.color,
          glowColor: widget.glowColor,
        ),
      ),
    );
  }
}

class _StarBurstPainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  final Color glowColor;
  late final Path _star;
  late final double _starLen;

  _StarBurstPainter({
    required this.t,
    required this.color,
    required this.glowColor,
  }) : super(repaint: t) {
    final c = Offset(const Size(104, 104).width / 2, 52);
    _star = xgStarPath(c, 52 * 0.94);
    var len = 0.0;
    for (final m in _star.computeMetrics()) {
      len += m.length;
    }
    _starLen = len;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    canvas.save();
    canvas.scale(size.width / 104, size.height / 104);

    // 光晕环：0.15 → 1.0 向外扩散淡出（多层半透明圆，不用 blur）。
    final glowP = _seg(v, 0.12, 1.0);
    if (glowP > 0 && glowP < 1) {
      final r = 30 + 26 * Curves.easeOutCubic.transform(glowP);
      final a = (1 - glowP) * 0.30;
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = glowColor.withValues(alpha: a);
      canvas.drawCircle(const Offset(52, 52), r, ring);
      canvas.drawCircle(
        const Offset(52, 52),
        r * 0.72,
        Paint()..color = glowColor.withValues(alpha: a * 0.35),
      );
    }

    // 第一段：描边沿路径长满一圈（0 → 0.42）。
    final p1 = _seg(v, 0.0, 0.42);
    if (p1 > 0) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color;
      final end = _starLen * Curves.easeOutCubic.transform(p1);
      for (final m in _star.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, math.min(end, m.length)), stroke);
      }
    }

    // 第二段：金色从中心涨满（0.38 → 0.66）+ 轻微回弹。
    final p2 = _seg(v, 0.38, 0.66);
    if (p2 > 0) {
      final e = Curves.easeOutBack.transform(p2).clamp(0.0, 1.08).toDouble();
      canvas.save();
      canvas.translate(52, 52);
      canvas.scale(0.55 + 0.45 * e);
      canvas.translate(-52, -52);
      canvas.drawPath(
        _star,
        Paint()..color = color.withValues(alpha: _clamp01(p2 * 2.2)),
      );
      canvas.restore();
    }

    // 第三段：高光扫过（0.66 → 0.9）——用一条倾斜的半透明白带裁在星内。
    final p3 = _seg(v, 0.66, 0.90);
    if (p3 > 0 && p3 < 1) {
      canvas.save();
      canvas.clipPath(_star);
      final sweepX = -60 + 224 * Curves.easeInOutCubic.transform(p3);
      final band = Path()
        ..moveTo(sweepX - 18, 0)
        ..lineTo(sweepX + 18, 0)
        ..lineTo(sweepX + 48, 104)
        ..lineTo(sweepX + 12, 104)
        ..close();
      canvas.drawPath(
        band,
        Paint()..color = Colors.white.withValues(alpha: 0.55),
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StarBurstPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.glowColor != glowColor;
}

/// 纸屑彩带：12–16 片圆角小纸屑 / 迷你四角星，从中心向两侧抛出、受重力下落、自转、淡出。
/// 一次性播放；减少动效时不绘制（终态为无纸屑）。
class XgConfetti extends StatefulWidget {
  final double width;
  final double height;
  final List<Color> colors;
  final int count;
  final Duration duration;
  final bool animate;

  const XgConfetti({
    super.key,
    this.width = 320,
    this.height = 320,
    required this.colors,
    this.count = 14,
    this.duration = const Duration(milliseconds: 900),
    this.animate = true,
  });

  @override
  State<XgConfetti> createState() => _XgConfettiState();
}

class _XgConfettiState extends State<XgConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.width, widget.height),
          painter: _ConfettiPainter(
            t: _c,
            colors: widget.colors,
            count: widget.count,
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> t;
  final List<Color> colors;
  final int count;
  late final List<_Particle> _particles;

  _ConfettiPainter({
    required this.t,
    required this.colors,
    required this.count,
  }) : super(repaint: t) {
    final rnd = math.Random(20270101);
    _particles = List.generate(count, (i) {
      final angle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.25;
      final speed = 0.55 + rnd.nextDouble() * 0.55;
      return _Particle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        size: 5 + rnd.nextDouble() * 4,
        spin: (rnd.nextDouble() - 0.5) * 9,
        color: colors[i % colors.length],
        star: i % 3 == 0,
        drift: (rnd.nextDouble() - 0.5) * 0.25,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    final fade = v < 0.72 ? 1.0 : _clamp01((1 - v) / 0.28);
    final origin = Offset(size.width / 2, size.height * 0.42);
    final k = size.shortestSide * v;
    for (final p in _particles) {
      // 重力：水平匀速（带轻微风偏），垂直加速下落。
      final x = origin.dx + (p.vx + p.drift) * k;
      final y = origin.dy + p.vy * k + 0.85 * k * v;
      final rect = Rect.fromCenter(
        center: Offset(x, y),
        width: p.size,
        height: p.star ? p.size : p.size * 1.6,
      );
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.rotate(p.spin * v);
      canvas.translate(-rect.center.dx, -rect.center.dy);
      if (p.star) {
        canvas.drawPath(
          xgStarPath(rect.center, p.size * 0.78),
          paint,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(p.size * 0.32)),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => false;
}

class _Particle {
  final double vx, vy, size, spin, drift;
  final Color color;
  final bool star;
  const _Particle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.spin,
    required this.color,
    required this.star,
    required this.drift,
  });
}

/// 里程碑撒星：8 颗小四角星沿 8 个方向抛物散开并淡出（一次性）。
class XgSparkleRadial extends StatefulWidget {
  final double size;
  final Color color;
  final int count;
  final Duration duration;
  final bool animate;

  const XgSparkleRadial({
    super.key,
    this.size = 260,
    required this.color,
    this.count = 8,
    this.duration = const Duration(milliseconds: 600),
    this.animate = true,
  });

  @override
  State<XgSparkleRadial> createState() => _XgSparkleRadialState();
}

class _XgSparkleRadialState extends State<XgSparkleRadial>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _SparklePainter(
            t: _c,
            color: widget.color,
            count: widget.count,
          ),
        ),
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  final int count;

  _SparklePainter({
    required this.t,
    required this.color,
    required this.count,
  }) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    final e = Curves.easeOutCubic.transform(v);
    final fade = _clamp01(1 - v * v);
    final c = Offset(size.width / 2, size.height / 2);
    final maxR = size.shortestSide * 0.46;
    for (var i = 0; i < count; i++) {
      final angle = -math.pi / 2 + i * (2 * math.pi / count);
      final r = maxR * e;
      final pos = Offset(
        c.dx + math.cos(angle) * r,
        c.dy + math.sin(angle) * r + 16 * v * v,
      );
      final s = (size.shortestSide * 0.036) * (1 - 0.4 * v);
      canvas.drawPath(
        xgStarPath(pos, s, rotation: angle + v * 1.2),
        Paint()..color = color.withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter oldDelegate) => false;
}

/// 「从哪来到哪去」的容器变换路由：新页面从 [fromRect]（全屏坐标）展开成整屏，
/// 返回时沿原路收回。所有内容按整屏布局，通过圆角矩形裁剪逐步揭示；
/// 中途返回会自然反向收回，可打断。
class XgMorphRoute<T> extends PageRouteBuilder<T> {
  XgMorphRoute({
    required WidgetBuilder builder,
    this.fromRect,
    this.fromRadius = 16,
    super.settings,
    Color barrierColor = const Color(0x66000000),
  }) : super(
          transitionDuration: XgMotion.normal,
          reverseTransitionDuration: XgMotion.fast,
          opaque: false,
          barrierColor: barrierColor,
          barrierDismissible: false,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder:
              (context, animation, secondaryAnimation, child) {
            if (MediaQuery.disableAnimationsOf(context)) {
              return FadeTransition(opacity: animation, child: child);
            }
            final curved = CurvedAnimation(
              parent: animation,
              curve: XgMotion.standard,
              reverseCurve: XgMotion.standard,
            );
            if (fromRect == null) {
              return FadeTransition(opacity: curved, child: child);
            }
            return AnimatedBuilder(
              animation: curved,
              child: child,
              builder: (context, child) {
                return ClipPath(
                  clipper: _MorphClipper(
                    from: fromRect,
                    t: curved.value,
                    radius: fromRadius,
                  ),
                  child: Opacity(
                    opacity: _clamp01(curved.value * 1.4),
                    child: child,
                  ),
                );
              },
            );
          },
        );

  final Rect? fromRect;
  final double fromRadius;
}

class _MorphClipper extends CustomClipper<Path> {
  final Rect from;
  final double t;
  final double radius;

  const _MorphClipper({
    required this.from,
    required this.t,
    required this.radius,
  });

  @override
  Path getClip(Size size) {
    final end = Offset.zero & size;
    final rect = Rect.lerp(from, end, _clamp01(t))!;
    final r = radius * (1 - _clamp01(t));
    return Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
  }

  @override
  bool shouldReclip(covariant _MorphClipper oldClipper) =>
      oldClipper.t != t || oldClipper.from != from;
}

/// 径向揭示：颜色从 [origin]（本地坐标）以圆形扩开铺满（主题切换「从哪来」）。
class XgRadialReveal extends StatelessWidget {
  final Offset origin;
  final Widget child;
  final Duration duration;

  const XgRadialReveal({
    super.key,
    required this.origin,
    required this.child,
    this.duration = XgMotion.slow,
  });

  @override
  Widget build(BuildContext context) {
    if (XgMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: XgMotion.standard,
      builder: (context, t, child) {
        return ClipPath(
          clipper: _CircleRevealClipper(origin: origin, t: t),
          child: child,
        );
      },
      child: child,
    );
  }
}

class _CircleRevealClipper extends CustomClipper<Path> {
  final Offset origin;
  final double t;

  const _CircleRevealClipper({required this.origin, required this.t});

  @override
  Path getClip(Size size) {
    final maxR = math.sqrt(size.width * size.width + size.height * size.height);
    return Path()
      ..addOval(Rect.fromCircle(center: origin, radius: maxR * t));
  }

  @override
  bool shouldReclip(covariant _CircleRevealClipper oldClipper) =>
      oldClipper.t != t || oldClipper.origin != origin;
}

/// C6 主题色径向揭示：以 [origin]（全屏坐标）为圆心，新主题底色从指尖扩开铺满全屏后淡出。
/// 这是一次性叠加层，不承载交互；减少动效时由调用方直接跳过。
class XgRadialWash extends StatefulWidget {
  final Offset origin;
  final Color color;
  final Duration duration;
  final VoidCallback? onCompleted;

  const XgRadialWash({
    super.key,
    required this.origin,
    required this.color,
    this.duration = const Duration(milliseconds: 460),
    this.onCompleted,
  });

  @override
  State<XgRadialWash> createState() => _XgRadialWashState();
}

class _XgRadialWashState extends State<XgRadialWash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onCompleted?.call();
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _RadialWashPainter(
            t: _c,
            origin: widget.origin,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _RadialWashPainter extends CustomPainter {
  final Animation<double> t;
  final Offset origin;
  final Color color;

  _RadialWashPainter({
    required this.t,
    required this.origin,
    required this.color,
  }) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = Curves.easeOutCubic.transform(t.value);
    final maxR = math.sqrt(size.width * size.width + size.height * size.height);
    final alpha =
        t.value < 0.72 ? 1.0 : (1 - (t.value - 0.72) / 0.28).clamp(0.0, 1.0);
    if (alpha <= 0) return;
    canvas.drawCircle(
      origin,
      maxR * v,
      Paint()..color = color.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _RadialWashPainter oldDelegate) => false;
}

