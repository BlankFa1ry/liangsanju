import 'package:material_ui/material_ui.dart';

/// 心光统一动效规范（V3.3）。
///
/// 设计原则：低刺激、克制、不抢内容；所有时长与曲线集中定义，
/// 并尊重系统「减少动态效果」无障碍设置（disableAnimationsOf）。
class XgMotion {
  XgMotion._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 360);
  static const Duration breathing = Duration(milliseconds: 900);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve soft = Curves.easeInOutCubic;
  static const Curve breath = Curves.easeInOutSine;

  /// 系统开启「减少动态效果」时统一归零，避免眩晕与不适。
  static Duration duration(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;

  /// 呼吸引导属于功能性视觉反馈，减少动效时缩短而非归零，保持引导可用。
  static Duration breathingOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 300)
          : breathing;
}

/// 统一页面转场路由：淡入 + 轻微上浮；尊重系统「减少动态效果」。
/// material_ui 的 MaterialApp 未暴露 pageTransitionsTheme，故由路由统一收口。
class XgPageRoute<T> extends PageRouteBuilder<T> {
  XgPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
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
                  begin: const Offset(0, 0.025),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}
