import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';

/// 1~5 级情绪选择器（V3.3 加入统一过渡与选中反馈）。
/// V3.3.2 起支持 [readOnly]：编辑页只展示自动判断的结果，不提供点选。
class MoodSelector extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final bool readOnly;

  const MoodSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final duration = XgMotion.duration(context, XgMotion.fast);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(5, (index) {
        final score = index + 1;
        final selected = score == value;
        final color = XgTheme.moodColor(score);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: readOnly ? null : () => onChanged(score),
                  child: AnimatedContainer(
                    duration: duration,
                    curve: XgMotion.standard,
                    height: 48,
                    decoration: BoxDecoration(
                      color: selected
                          ? color.withValues(alpha: 0.18)
                          : XgTheme.surface,
                      borderRadius: BorderRadius.circular(XgTheme.radiusButton),
                      border: Border.all(
                        color: selected ? color : XgTheme.divider,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: AnimatedScale(
                        scale: selected ? 1.2 : 1.0,
                        duration: duration,
                        curve: XgMotion.standard,
                        child: AnimatedContainer(
                          duration: duration,
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: color.withValues(alpha: 0.28),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedDefaultTextStyle(
                  duration: duration,
                  curve: XgMotion.standard,
                  style: TextStyle(
                    fontSize: XgTheme.fontBody,
                    color: selected ? color : XgTheme.textSub,
                    fontWeight:
                        selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                  child: Text(XgConstants.moodLabels[score] ?? ''),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
