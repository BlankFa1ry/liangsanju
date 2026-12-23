import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';

/// 1~5 级情绪选择器。
class MoodSelector extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const MoodSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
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
                  onTap: () => onChanged(score),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 46,
                    decoration: BoxDecoration(
                      color: selected
                          ? color.withValues(alpha: 0.18)
                          : XgTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? color : XgTheme.divider,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  XgConstants.moodLabels[score] ?? '',
                  style: TextStyle(
                    fontSize: 12,
                    color: selected ? color : XgTheme.textSub,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
