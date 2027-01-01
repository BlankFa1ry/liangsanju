import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// 两三句统一动效规范（V1.0 流体动效 v3：时长 + 弹簧 + 矢量）。
///
/// 设计原则：低刺激、克制、不抢内容；所有时长、曲线、弹簧集中定义。
/// 系统开启「减少动态效果」时不再直接归零（那样用户会觉得「完全没有动效」），
/// 而是收敛到 90ms 的极短过渡：既能看见变化，又不产生眩晕感。
class XgMotion {
  XgMotion._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration press = Duration(milliseconds: 140);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 280);
  static const Duration pop = Duration(milliseconds: 320);
  static const Duration popMicro = Duration(milliseconds: 180);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration sparkle = Duration(milliseconds: 600);
  static const Duration breathing = Duration(milliseconds: 900);
  static const Duration idleBreath = Duration(milliseconds: 6000);
  static const Duration breathCycle = Duration(milliseconds: 8000);
  static const Duration ripple = Duration(milliseconds: 700);
  static const Duration entrance = Duration(milliseconds: 260);
  static const Duration sheet = Duration(milliseconds: 360);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve soft = Curves.easeInOutCubic;
  static const Curve breath = Curves.easeInOutSine;
  static const Curve popCurve = Curves.easeOutBack;
  static const Curve pressCurve = Cubic(0.34, 1.56, 0.64, 1);
  static const Curve entranceCurve = Cubic(0.22, 0.9, 0.3, 1);

  /// 系统开启「减少动态效果」时收敛到极短过渡，而非完全静止。
  static Duration duration(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context)
          ? (value < instant ? value : instant)
          : value;

  /// 是否处于「减少动态效果」：矢量/弹簧/循环动画据此直接显示终态。
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// 呼吸引导属于功能性视觉反馈，减少动效时缩短而非归零，保持引导可用。
  static Duration breathingOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 300)
          : breathing;
}

/// 弹簧物理三档（Material 3 Expressive 思路：空间运动用弹簧，不用时长曲线）。
/// 由刚度 stiffness 与阻尼比 ζ 决定：snap 快而几乎不回弹；soft 柔而不回弹；bouncy 明显回弹。
class XgSpring {
  XgSpring._();

  static final SpringDescription snap =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 520, ratio: 0.85);
  static final SpringDescription soft =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 240, ratio: 1.0);
  static final SpringDescription bouncy =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 300, ratio: 0.55);

  /// 从 [from] 弹回 [to] 的模拟（用于按钮松手、松手回位）。
  static SpringSimulation settle({
    SpringDescription? spring,
    required double from,
    double to = 0,
    double velocity = 0,
  }) =>
      SpringSimulation(spring ?? snap, from, to, velocity);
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
        : Duration(milliseconds: order * 160);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: base + stagger,
      curve: XgMotion.entranceCurve,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 16),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
