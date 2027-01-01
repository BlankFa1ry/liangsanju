import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import 'xg_star_icon.dart';

/// V7：四角星每 4 秒「眨一次眼」（纵向 1→0.12→1，260ms），用于空态与关于页的小彩蛋。
/// 减少动效时完全静止；组件销毁即取消计时器，不遗留定时任务。
class XgBlinkStar extends StatefulWidget {
  final double size;
  final Color? color;
  final bool filled;

  const XgBlinkStar({
    super.key,
    required this.size,
    this.color,
    this.filled = false,
  });

  @override
  State<XgBlinkStar> createState() => _XgBlinkStarState();
}

class _XgBlinkStarState extends State<XgBlinkStar>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = XgMotion.reduced(context);
    if (reduced) {
      _timer?.cancel();
      _timer = null;
      _c.stop();
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 4), (_) {
        if (mounted) _c.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final star = XgStarIcon(
      size: widget.size,
      color: widget.color ?? XgTheme.primary.withValues(alpha: 0.5),
      filled: widget.filled,
    );
    return AnimatedBuilder(
      animation: _c,
      child: star,
      builder: (context, child) {
        // sin(π·t)：t=0/1 时为 1，t=0.5 时压到 0.12。
        final sy = 1.0 - 0.88 * math.sin(math.pi * _c.value);
        return Transform.scale(scaleY: sy, child: child);
      },
    );
  }
}
