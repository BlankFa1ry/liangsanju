import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';

/// 全站统一背景：顶部极浅青雾 → 底部近白的柔和渐变。
class XgBackdrop extends StatelessWidget {
  final Widget child;

  const XgBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [XgTheme.bgTop, XgTheme.bgBottom],
        ),
      ),
      child: child,
    );
  }
}

/// 主 Tab 页统一外壳（V1.0.1）：
/// 渐变底 + 安全区 + 超大黑体标题 + 可选副标题/右侧操作 + 页面内容。
/// 不再使用 Material AppBar，全站五个 Tab 共享同一套头部节奏。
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

/// 统一圆形浅底图标按钮（44×44）：标题栏右侧、卡片角落、工具条都用它。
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

/// 统一白色大圆角卡片容器：纯白、24 圆角、极轻投影、无描边；需要点击时包 InkWell。
class XgCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final double radius;
  final VoidCallback? onTap;

  const XgCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.color,
    this.radius = XgTheme.radiusCard,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final box = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: XgTheme.cardShadow,
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: color ?? XgTheme.surface,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );
    return Padding(padding: margin, child: box);
  }
}

/// 统一选择胶囊：单选/多选/筛选共用，选中填充主色，未选中浅灰底。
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
    );
  }
}

/// 屏内悬浮玻璃胶囊：真实背景模糊 + 半透明底 + 高光描边，四周始终留边在屏幕内。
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
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: border,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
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
