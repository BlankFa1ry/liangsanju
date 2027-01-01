import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'xg_page.dart';

/// 写作习惯统计：连续天数、近 30 天热力日历、时段分布。
class HabitStats extends StatelessWidget {
  final int streakDays;
  final int totalDiaries;
  final Map<DateTime, int> heatmap;
  final Map<int, int> hourDistribution;

  const HabitStats({
    super.key,
    required this.streakDays,
    required this.totalDiaries,
    required this.heatmap,
    required this.hourDistribution,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 29));
    final maxHour = hourDistribution.values.isEmpty
        ? 1
        : hourDistribution.values.reduce((a, b) => a > b ? a : b);

    return XgCard(padding: EdgeInsets.zero, 
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '写作习惯',
              style: TextStyle(
                  fontSize: XgTheme.fontSectionTitle,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Stat(text: '$streakDays 天', label: '连续记录'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Stat(text: '$totalDiaries 篇', label: '累计日记'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              '近 30 天记录热力',
              style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(30, (i) {
                final day =
                    DateTime(start.year, start.month, start.day + i);
                final count = heatmap[day] ?? 0;
                final opacity = count == 0
                    ? 0.0
                    : (0.3 + (count / 3).clamp(0.0, 1.0) * 0.7);
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Container(
                      height: 22,
                      decoration: BoxDecoration(
                        color: XgTheme.primary.withValues(alpha: opacity),
                        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                        border: Border.all(color: XgTheme.divider, width: 0.5),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(DateFormat('M/d').format(start),
                    style: TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.textSub)),
                Text(DateFormat('M/d').format(now),
                    style: TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.textSub)),
              ],
            ),
            if (hourDistribution.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                '常写时段',
                style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _topHours(hourDistribution)
                    .map(
                      (e) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: XgTheme.primarySoft,
                          borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                        ),
                        child: Text(
                          '${e.key}:00 · ${e.value} 篇',
                          style: TextStyle(
                              fontSize: XgTheme.fontLabel, color: XgTheme.primary),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: hourDistribution.values.isEmpty
                    ? 0
                    : hourDistribution.values.reduce((a, b) => a + b) /
                        (maxHour * 4),
                minHeight: 3,
                backgroundColor: XgTheme.divider,
                valueColor:
                    AlwaysStoppedAnimation<Color>(XgTheme.primary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<MapEntry<int, int>> _topHours(Map<int, int> distribution) {
    final list = distribution.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list.take(4).toList();
  }
}

class _Stat extends StatelessWidget {
  final String text;
  final String label;

  const _Stat({required this.text, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: XgTheme.background,
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
      ),
      child: Column(
        children: [
          Text(
            text,
            style: TextStyle(
                fontSize: XgTheme.fontPageTitle,
                fontWeight: FontWeight.w700,
                color: XgTheme.primary),
          ),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub)),
        ],
      ),
    );
  }
}
