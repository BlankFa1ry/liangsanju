import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';

/// 按钮三变体（V1.0）：Primary 用于每屏唯一主操作；Tonal 次按钮；Ghost 文字按钮。
enum XgButtonVariant { primary, tonal, ghost }

/// 两三句统一按钮（V1.0 视觉规范 §4.2）：
/// - 实色「底边 lip」做厚度（Primary 4px / Tonal 2px / Ghost 无），不用模糊阴影；
/// - 按下整体下沉 2px、底边收窄，松手用 snap 弹簧回位；
/// - 按下的柔光以指尖为圆心扩散（凝光：光跟手，不是装饰）；
/// - 尊重系统「减少动态效果」：不位移、不播光，只换底边色。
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
    this.radius = XgTheme.radiusButton,
  });

  @override
  State<XgButton> createState() => _XgButtonState();
}

class _XgButtonState extends State<XgButton> with TickerProviderStateMixin {
  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: XgMotion.press,
  );
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  Offset? _glowAt;

  double get _baseLip => switch (widget.variant) {
        XgButtonVariant.primary => 4,
        XgButtonVariant.tonal => 2,
        XgButtonVariant.ghost => 0,
      };

  @override
  void dispose() {
    _lift.dispose();
    _glow.dispose();
    super.dispose();
  }

  bool get _enabled => widget.onPressed != null;

  void _onTapDown(TapDownDetails d) {
    if (!_enabled) return;
    final local = d.localPosition;
    _glowAt = Offset(local.dx, local.dy - _baseLip);
    if (XgMotion.reduced(context)) return;
    _lift.animateTo(1, duration: XgMotion.press, curve: XgMotion.standard);
    _glow.forward(from: 0);
  }

  void _release() {
    if (!_enabled || XgMotion.reduced(context)) return;
    _lift.animateWith(
      XgSpring.settle(spring: XgSpring.snap, from: _lift.value),
    );
  }

  void _onTapUp(TapUpDetails d) {
    _release();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final Color bg;
    final Color fg;
    final Color lip;
    final Color glowColor;
    Color? border;
    switch (widget.variant) {
      case XgButtonVariant.primary:
        bg = XgTheme.primary;
        fg = XgTheme.onPrimary;
        lip = XgTheme.primaryLip;
        glowColor = fg;
        break;
      case XgButtonVariant.tonal:
        bg = XgTheme.primarySoft;
        fg = XgTheme.primary;
        lip = XgTheme.primary.withValues(alpha: 0.20);
        glowColor = XgTheme.primary;
        border = XgTheme.primary.withValues(alpha: 0.40);
        break;
      case XgButtonVariant.ghost:
        bg = Colors.transparent;
        fg = XgTheme.primary;
        lip = Colors.transparent;
        glowColor = XgTheme.primary;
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
              animation: Listenable.merge([_lift, _glow]),
              builder: (context, _) {
                final lift = _lift.value.clamp(0.0, 1.0);
                return Transform.translate(
                  offset: Offset(0, 2 * lift),
                  child: CustomPaint(
                    painter: _XgButtonPainter(
                      bg: bg,
                      fg: fg,
                      lip: lip,
                      baseLip: _baseLip,
                      lift: lift,
                      radius: widget.radius,
                      border: border,
                      glowAt: _glowAt,
                      glowT: _glow.value,
                      glowColor: glowColor,
                      glowEnabled: widget.variant != XgButtonVariant.ghost,
                    ),
                    child: SizedBox(
                      height: widget.height - _baseLip,
                      width: widget.expand ? double.infinity : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Center(child: content),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _XgButtonPainter extends CustomPainter {
  final Color bg;
  final Color fg;
  final Color lip;
  final double baseLip;
  final double lift;
  final double radius;
  final Color? border;
  final Offset? glowAt;
  final double glowT;
  final Color glowColor;
  final bool glowEnabled;

  const _XgButtonPainter({
    required this.bg,
    required this.fg,
    required this.lip,
    required this.baseLip,
    required this.lift,
    required this.radius,
    required this.border,
    required this.glowAt,
    required this.glowT,
    required this.glowColor,
    required this.glowEnabled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );

    // 底边：比本体多露出 baseLip，按下时收窄（4→2）。
    if (baseLip > 0) {
      final lipH = baseLip - 2 * lift;
      final lipRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height + lipH),
        Radius.circular(radius),
      );
      canvas.drawRRect(lipRect, Paint()..color = lip);
    }

    canvas.drawRRect(body, Paint()..color = bg);

    // 凝光：指尖柔光在按钮内扩散（多层半透明圆，不用 blur）。
    if (glowEnabled && glowAt != null && glowT > 0 && glowT < 1) {
      canvas.save();
      canvas.clipRRect(body);
      final r = size.longestSide * (0.18 + 0.85 * Curves.easeOutCubic.transform(glowT));
      final a = (1 - glowT) * 0.20;
      for (final k in const [1.0, 0.72, 0.44]) {
        canvas.drawCircle(
          glowAt!,
          r * k,
          Paint()..color = glowColor.withValues(alpha: a * (1.6 - k)),
        );
      }
      canvas.restore();
    }

    if (border != null) {
      canvas.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = border!,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _XgButtonPainter old) =>
      old.bg != bg ||
      old.lip != lip ||
      old.lift != lift ||
      old.glowT != glowT ||
      old.glowAt != glowAt ||
      old.border != border ||
      old.baseLip != baseLip;
}
