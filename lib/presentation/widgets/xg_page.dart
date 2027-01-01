import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';

/// 全站统一背景（V1.1 晨雾流光）：
/// 四段清透晨雾渐变 + 四角青绿/天蓝/暖黄/淡紫柔光晕，不用一张底图、离线可用。
class XgBackdrop extends StatelessWidget {
  final Widget child;

  const XgBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = XgTheme.backdropColors;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-0.35, -1),
              end: const Alignment(0.35, 1),
              colors: colors,
              stops: const [0.0, 0.34, 0.66, 1.0],
            ),
          ),
        ),
        Positioned(
          top: -150,
          left: -120,
          width: 360,
          height: 360,
          child: IgnorePointer(child: _Halo(color: XgTheme.haloMint)),
        ),
        Positioned(
          top: -90,
          right: -140,
          width: 320,
          height: 320,
          child: IgnorePointer(child: _Halo(color: XgTheme.haloSky)),
        ),
        Positioned(
          bottom: 40,
          right: -130,
          width: 340,
          height: 340,
          child: IgnorePointer(child: _Halo(color: XgTheme.haloSun)),
        ),
        Positioned(
          bottom: -120,
          left: -130,
          width: 340,
          height: 340,
          child: IgnorePointer(child: _Halo(color: XgTheme.haloLilac)),
        ),
        child,
      ],
    );
  }
}

class _Halo extends StatelessWidget {
  final Color color;

  const _Halo({required this.color});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
          stops: const [0.0, 1.0],
        ),
      ),
    );
  }
}

/// 主 Tab 页统一外壳（V1.1）：
/// 晨雾底 + 安全区 + 27/800 超大标题 + 可选副标题/右侧操作 + 页面内容。
class XgPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets headerPadding;

  const XgPage({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    this.headerPadding = const EdgeInsets.fromLTRB(20, 8, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    return XgBackdrop(
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: headerPadding,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: XgTheme.fontDisplay,
                            fontWeight: FontWeight.w800,
                            color: XgTheme.textMain,
                            height: 1.15,
                            letterSpacing: -0.6,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: XgTheme.fontBodySm,
                              color: XgTheme.textSub,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// 统一圆形玻璃图标按钮（44×44）：标题栏右侧、卡片角落、工具条都用它。
class XgIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;
  final bool highlighted;
  final Key? iconKey;

  const XgIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 44,
    this.highlighted = false,
    this.iconKey,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: AnimatedContainer(
            duration: XgMotion.duration(context, XgMotion.fast),
            curve: XgMotion.standard,
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlighted ? XgTheme.primarySoft : XgTheme.chipBg,
              shape: BoxShape.circle,
              border: Border.all(
                color: highlighted ? XgTheme.primary : XgTheme.cardStroke,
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
              icon,
              key: iconKey,
              size: size * 0.5,
              color: highlighted ? XgTheme.primary : XgTheme.textMain,
            ),
          ),
        ),
      ),
    );
  }
}

/// 统一玻璃卡片（V1.1 晨雾流光）：
/// 52% 白 + backdrop blur(18) + 1px 高光白边 + 顶部内高光 + 柔影；26 圆角。
/// 需要点击时内部用透明 Material + InkWell，水波仍在玻璃卡内。
class XgCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final double radius;
  final VoidCallback? onTap;
  final bool hero;
  final bool blur;

  const XgCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.color,
    this.radius = XgTheme.radiusCard,
    this.onTap,
    this.hero = false,
    this.blur = true,
  });

  @override
  Widget build(BuildContext context) {
    final border = BorderRadius.circular(radius);
    final body = Container(
      decoration: BoxDecoration(
        borderRadius: border,
        color: hero ? null : (color ?? XgTheme.cardFill),
        gradient: hero
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: XgTheme.heroGradient,
                stops: const [0.0, 0.52, 1.0],
              )
            : null,
        border: Border.all(
          color: hero ? XgTheme.heroBorder : XgTheme.cardStroke,
          width: 1,
        ),
      ),
      child: Material(
        color: XgTheme.surface.withValues(alpha: 0.0),
        borderRadius: border,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                borderRadius: border,
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );
    final glass = ClipRRect(
      borderRadius: border,
      child: blur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: body,
            )
          : body,
    );
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: border,
          boxShadow: [
            BoxShadow(
              color: XgTheme.cardShadow,
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: RepaintBoundary(child: glass),
      ),
    );
  }
}

/// 统一选择胶囊：白玻璃底 + 高光边；选中实心青绿；切换时轻弹一下。
class XgChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool dense;

  const XgChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? XgTheme.onPrimary : XgTheme.textMain;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          key: ValueKey<String>('pill-$label-$selected'),
          tween: Tween<double>(begin: selected ? 0.90 : 1.0, end: 1.0),
          duration: XgMotion.duration(context, XgMotion.popMicro),
          curve: XgMotion.popCurve,
          builder: (context, v, child) =>
              Transform.scale(scale: v, child: child),
          child: AnimatedContainer(
            duration: XgMotion.duration(context, XgMotion.fast),
            curve: XgMotion.standard,
            padding: EdgeInsets.symmetric(
              horizontal: dense ? 12 : 14,
              vertical: dense ? 7 : 9,
            ),
            decoration: BoxDecoration(
              color: selected ? XgTheme.primary : XgTheme.chipBg,
              borderRadius: BorderRadius.circular(XgTheme.radiusPill),
              border: Border.all(
                color: selected
                    ? XgTheme.primary.withValues(alpha: 0.45)
                    : XgTheme.cardStroke,
                width: 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: XgTheme.primary.withValues(alpha: 0.22),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: fg),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: XgTheme.fontBodySm,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                    height: 1.2,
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

/// 屏内悬浮玻璃胶囊（L3）：blur 24 + 55% 白底 + 高光描边，四周始终留边。
class XgGlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  const XgGlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(6),
    this.radius = XgTheme.radiusPill,
  });

  @override
  Widget build(BuildContext context) {
    final border = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: border,
        boxShadow: [
          BoxShadow(
            color: XgTheme.cardShadow,
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: border,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: XgTheme.glass,
              borderRadius: border,
              border: Border.all(color: XgTheme.glassBorder, width: 1),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
