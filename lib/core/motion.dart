import 'package:material_ui/material_ui.dart';

/// 心光统一动效规范（V3.3.2 增强可见度）。
///
/// 设计原则：低刺激、克制、不抢内容；所有时长与曲线集中定义。
/// 系统开启「减少动态效果」时不再直接归零（那样用户会觉得「完全没有动效」），
/// 而是收敛到 90ms 的极短过渡：既能看见变化，又不产生眩晕感。
class XgMotion {
  XgMotion._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration breathing = Duration(milliseconds: 900);
  static const Duration ripple = Duration(milliseconds: 3800);
  static const Duration entrance = Duration(milliseconds: 320);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve soft = Curves.easeInOutCubic;
  static const Curve breath = Curves.easeInOutSine;
  static const Curve pop = Curves.easeOutBack;

  /// 系统开启「减少动态效果」时收敛到极短过渡，而非完全静止。
  static Duration duration(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context)
          ? (value < instant ? value : instant)
          : value;

  /// 呼吸引导属于功能性视觉反馈，减少动效时缩短而非归零，保持引导可用。
  static Duration breathingOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 300)
          : breathing;
}

/// 统一页面转场路由：淡入 + 上浮 + 轻微放大；尊重系统「减少动态效果」。
/// material_ui 的 MaterialApp 未暴露 pageTransitionsTheme，故由路由统一收口。
class XgPageRoute<T> extends PageRouteBuilder<T> {
  XgPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          transitionDuration: XgMotion.normal,
          reverseTransitionDuration: XgMotion.fast,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder:
              (context, animation, secondaryAnimation, child) {
            if (MediaQuery.disableAnimationsOf(context)) return child;
            final curved =
                CurvedAnimation(parent: animation, curve: XgMotion.standard);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
                  child: child,
                ),
              ),
            );
          },
        );
}

/// 错落入场：内容淡入并轻微上浮，可给 [order] 制造依次浮现的节奏。
class XgEntrance extends StatelessWidget {
  final Widget child;
  final int order;

  const XgEntrance({super.key, required this.child, this.order = 0});

  @override
  Widget build(BuildContext context) {
    final base = XgMotion.duration(context, XgMotion.entrance);
    final stagger = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: order * 55);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: base + stagger,
      curve: XgMotion.standard,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 18),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
