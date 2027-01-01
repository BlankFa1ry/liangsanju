import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';

/// 按钮三变体（V1.0.1 统一）：Primary 每屏唯一主操作；Tonal 次操作；Ghost 文字按钮。
enum XgButtonVariant { primary, tonal, ghost }

/// 两三句统一按钮（V1.0.1 清新扁平胶囊）：
/// - 去掉 V1.0 的 4px 厚底边与果冻回弹，改为轻量扁平胶囊；
/// - 按下整体轻缩到 0.97，松手用 snap 弹簧回位；指尖柔光保留但更淡；
/// - 尊重系统「减少动态效果」：不缩放、不播光，只换底色。
class XgButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final XgButtonVariant variant;
  final IconData? icon;
  final Widget? leading;
  final bool expand;
  final double height;
  final double radius;

  const XgButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = XgButtonVariant.primary,
    this.icon,
    this.leading,
    this.expand = false,
    this.height = 48,
    this.radius = XgTheme.radiusPill,
  });

  @override
  State<XgButton> createState() => _XgButtonState();
}

class _XgButtonState extends State<XgButton> with TickerProviderStateMixin {
  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: XgMotion.press,
  );
  late final AnimationController _halo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void dispose() {
    _halo.dispose();
    _lift.dispose();
    super.dispose();
  }

  bool get _enabled => widget.onPressed != null;

  void _onTapDown(TapDownDetails d) {
    if (!_enabled || XgMotion.reduced(context)) return;
    // 只保留整颗按钮的轻压缩放，不再画局部指尖光斑（局部亮块像没铺满的波浪）。
    _lift.animateTo(1, duration: XgMotion.press, curve: XgMotion.standard);
  }

  void _release() {
    if (!_enabled || XgMotion.reduced(context)) return;
    _lift.animateWith(
      XgSpring.settle(spring: XgSpring.snap, from: _lift.value),
    );
  }

  void _onTapUp(TapUpDetails d) {
    _release();
    // 定版动效「06 按钮按压回弹」：松手时一圈很淡的光晕向外散开。
    if (_enabled && !XgMotion.reduced(context)) {
      _halo.forward(from: 0);
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final Color bg;
    final Color fg;
    List<Color>? gradient;
    Color? borderColor;
    switch (widget.variant) {
      case XgButtonVariant.primary:
        bg = XgTheme.primary;
        fg = XgTheme.onPrimary;
        gradient = XgTheme.primaryGradient;
        break;
      case XgButtonVariant.tonal:
        bg = XgTheme.primarySoft;
        fg = XgTheme.primary;
        borderColor = XgTheme.cardStroke;
        break;
      case XgButtonVariant.ghost:
        bg = XgTheme.chipBg;
        fg = XgTheme.primary;
        borderColor = XgTheme.cardStroke;
        break;
    }

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: 18, color: fg),
          const SizedBox(width: 8),
        ],
        if (widget.leading != null) ...[
          widget.leading!,
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: XgTheme.fontButton,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.1,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _release,
          onTap: enabled ? () {} : null,
          child: SizedBox(
            height: widget.height,
            width: widget.expand ? double.infinity : null,
            child: AnimatedBuilder(
              animation: _lift,
              builder: (context, _) {
                final lift = _lift.value.clamp(0.0, 1.0);
                final scale = 1 - 0.03 * lift;
                final body = CustomPaint(
                  painter: _XgButtonPainter(
                    bg: bg,
                    gradient: gradient,
                    borderColor: borderColor,
                    radius: widget.radius,
                    topHighlight: fg,
                  ),
                  child: SizedBox(
                    height: widget.height,
                    width: widget.expand ? double.infinity : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Center(child: content),
                    ),
                  ),
                );
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _halo,
                      builder: (context, _) {
                        final p = _halo.value;
                        if (p <= 0 || p >= 1) {
                          return const SizedBox.shrink();
                        }
                        return Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _ButtonHaloPainter(
                                progress: p,
                                radius: widget.radius,
                                color: fg,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    Transform.scale(scale: scale, child: body),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonHaloPainter extends CustomPainter {
  final double progress;
  final double radius;
  final Color color;

  const _ButtonHaloPainter({
    required this.progress,
    required this.radius,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final e = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final inflate = 2 + 7 * e;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.inflate(inflate),
      Radius.circular(radius),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withValues(alpha: (1 - e) * 0.26),
    );
  }

  @override
  bool shouldRepaint(covariant _ButtonHaloPainter old) =>
      old.progress != progress || old.color != color;
}

class _XgButtonPainter extends CustomPainter {
  final Color bg;
  final List<Color>? gradient;
  final Color? borderColor;
  final double radius;
  final Color topHighlight;

  const _XgButtonPainter({
    required this.bg,
    this.gradient,
    this.borderColor,
    required this.radius,
    required this.topHighlight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final rect = Offset.zero & size;
    if (gradient != null && gradient!.length >= 2) {
      canvas.drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient!,
          ).createShader(rect),
      );
      // 顶部内高光，让主按钮像一块润泽的玻璃。
      canvas.save();
      canvas.clipRRect(body);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.46),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              topHighlight.withValues(alpha: 0.20),
              topHighlight.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
      canvas.restore();
    } else {
      canvas.drawRRect(body, Paint()..color = bg);
      if (borderColor != null) {
        canvas.drawRRect(
          body.deflate(0.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = borderColor!,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _XgButtonPainter old) =>
      old.bg != bg || old.gradient != gradient || old.borderColor != borderColor;
}
