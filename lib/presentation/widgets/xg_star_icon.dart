import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 与「两三句」N4 应用图标同源的四角星符号（品牌唯一装饰符号）。
/// 用 CustomPainter 绘制圆润内凹的四角星，不新增任何依赖或矢量资源。
class XgStarIcon extends StatelessWidget {
  final double size;
  final Color color;
  final bool filled;

  const XgStarIcon({
    super.key,
    required this.color,
    this.size = 24,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '星标',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _XgStarPainter(color: color, filled: filled),
        ),
      ),
    );
  }
}

class _XgStarPainter extends CustomPainter {
  final Color color;
  final bool filled;

  const _XgStarPainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    const quarter = math.pi / 2;
    final outer = size.width / 2 * 0.94;
    final inner = outer * 0.30;
    final path = Path();

    for (var i = 0; i < 4; i++) {
      final angle = -math.pi / 2 + i * quarter;
      final tip = Offset(
        c.dx + math.cos(angle) * outer,
        c.dy + math.sin(angle) * outer,
      );
      final valleyAngle = angle + quarter / 2;
      final valley = Offset(
        c.dx + math.cos(valleyAngle) * inner,
        c.dy + math.sin(valleyAngle) * inner,
      );
      final nextAngle = angle + quarter;
      final nextTip = Offset(
        c.dx + math.cos(nextAngle) * outer,
        c.dy + math.sin(nextAngle) * outer,
      );
      if (i == 0) {
        path.moveTo(tip.dx, tip.dy);
      }
      path.quadraticBezierTo(valley.dx, valley.dy, nextTip.dx, nextTip.dy);
    }
    path.close();

    final paint = Paint()..color = color;
    if (filled) {
      paint.style = PaintingStyle.fill;
    } else {
      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = (size.width * 0.085).clamp(1.4, 2.4).toDouble();
      paint.strokeCap = StrokeCap.round;
      paint.strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _XgStarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}
