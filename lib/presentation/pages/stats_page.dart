import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/circumplex_chart.dart';
import '../widgets/habit_stats.dart';
import '../widgets/keyword_cloud.dart';
import '../widgets/mood_calendar.dart';
import '../widgets/xg_page.dart';

/// 统计页：情绪走势、Plutchik 分布、二维雷达、关键词云、写作习惯。
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int _range = 7;
  bool _calendarMode = false;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Consumer<AppState>(
      builder: (context, state, _) {
        if (state.loading) {
          return Center(
            child: CircularProgressIndicator(color: XgTheme.primary),
          );
        }
        return FutureBuilder<List<DailyMood>>(
          future: _calendarMode ? null : state.dailyStats(_range),
          builder: (context, snapshot) {
            final points = snapshot.data ?? const <DailyMood>[];
            return XgPage(
              title: '趋势',
              subtitle: '看看这些天的心情起伏',
              child: ListView(
              physics: XgMotion.listPhysics,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 136),
              children: [
                Row(
                  children: [
                    _RangeButton(
                      label: '近 7 天',
                      selected: !_calendarMode && _range == 7,
                      onTap: () => setState(() {
                        _calendarMode = false;
                        _range = 7;
                      }),
                    ),
                    const SizedBox(width: 8),
                    _RangeButton(
                      label: '近 30 天',
                      selected: !_calendarMode && _range == 30,
                      onTap: () => setState(() {
                        _calendarMode = false;
                        _range = 30;
                      }),
                    ),
                    const SizedBox(width: 8),
                    _RangeButton(
                      label: '月历',
                      selected: _calendarMode,
                      onTap: () => setState(() => _calendarMode = true),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                XgEntrance(order: 0, child: _SummaryRow(state: state)),
                if (_calendarMode) ...[
                  const SizedBox(height: 16),
                  XgEntrance(
                    order: 1,
                    child: MoodCalendar(diaries: state.diaries),
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  XgEntrance(
                    order: 1,
                    child: XgCard(
                  margin: EdgeInsets.zero,
                  padding: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            '情绪走势',
                            style: TextStyle(
                              fontSize: XgTheme.fontSectionTitle,
                              fontWeight: FontWeight.w600,
                              color: XgTheme.textMain,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 200,
                          child: points.isEmpty
                              ? Center(
                                  child: Text(
                                    '这个区间还没有记录',
                                    style: TextStyle(
                                        fontSize: XgTheme.fontBody, color: XgTheme.textSub),
                                  ),
                                )
                              // V6 趋势图生长：沿用 fl_chart 自带动画，折线从基线长出（600ms）。
                              : LineChart(
                                  _chartData(points),
                                  duration: XgMotion.reduced(context)
                                      ? Duration.zero
                                      : XgMotion.sparkle,
                                  curve: XgMotion.standard,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                  ),
                const SizedBox(height: 16),
                XgEntrance(
                  order: 2,
                  child: CircumplexChart(diaries: state.diaries),
                ),
                const SizedBox(height: 16),
                FutureBuilder<Map<int, int>>(
                  future: state.moodDistribution(),
                  builder: (context, dist) {
                    final data = dist.data ?? const <int, int>{};
                    final total = data.values.fold<int>(0, (a, b) => a + b);
                    return XgCard(
                      margin: EdgeInsets.zero,
                      padding: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '心情等级分布',
                              style: TextStyle(
                                fontSize: XgTheme.fontSectionTitle,
                                fontWeight: FontWeight.w600,
                                color: XgTheme.textMain,
                              ),
                            ),
                            const SizedBox(height: 14),
                            for (var score = 5; score >= 1; score--)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 34,
                                      child: Text(
                                        XgConstants.moodLabels[score] ?? '',
                                        style: TextStyle(
                                            fontSize: XgTheme.fontBody,
                                            color: XgTheme.textSub),
                                      ),
                                    ),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(XgTheme.radiusSmall),
                                        child: LinearProgressIndicator(
                                          value: total == 0
                                              ? 0
                                              : (data[score] ?? 0) / total,
                                          minHeight: 10,
                                          backgroundColor: XgTheme.divider,
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                            XgTheme.moodColor(score),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      width: 28,
                                      child: Text(
                                        '${data[score] ?? 0}',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                            fontSize: XgTheme.fontBody,
                                            color: XgTheme.textSub),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                FutureBuilder<Map<String, int>>(
                  future: state.emotionDistribution(),
                  builder: (context, dist) {
                    final data = dist.data ?? const <String, int>{};
                    return XgCard(
                      margin: EdgeInsets.zero,
                      padding: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '8 种基本情绪分布',
                              style: TextStyle(
                                fontSize: XgTheme.fontSectionTitle,
                                fontWeight: FontWeight.w600,
                                color: XgTheme.textMain,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (data.isEmpty)
                              Text('记录具体情绪后显示',
                                  style: TextStyle(
                                      fontSize: XgTheme.fontBody, color: XgTheme.textSub))
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: data.entries
                                    .take(12)
                                    .map(
                                      (e) => Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: EmotionCatalog.colorOf(e.key)
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(XgTheme.radiusSmall),
                                        ),
                                        child: Text(
                                          '${EmotionCatalog.labelOf(e.key)} ${e.value}',
                                          style: TextStyle(
                                            fontSize: XgTheme.fontBody,
                                            color: EmotionCatalog.colorOf(e.key),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                KeywordCloud(keywords: state.keywordCloud()),
                const SizedBox(height: 16),
                HabitStats(
                  streakDays: state.streakDays,
                  totalDiaries: state.diaries.length,
                  heatmap: state.heatmap30Days,
                  hourDistribution: state.writingHourDistribution,
                ),
                ],
              ],
            ),
          );
          },
        );
      },
    );
  }

  LineChartData _chartData(List<DailyMood> points) {
    final spots = <FlSpot>[];
    final labels = <int, String>{};
    for (var i = 0; i < points.length; i++) {
      spots.add(FlSpot(i.toDouble(), points[i].average));
      labels[i] = DateFormat('M/d').format(points[i].day);
    }
    final interval = _range == 7 ? 1.0 : 6.0;
    return LineChartData(
      minY: 1,
      maxY: 5,
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: 1,
        getDrawingHorizontalLine: (_) =>
            FlLine(color: XgTheme.divider, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: 1,
            reservedSize: 28,
            getTitlesWidget: (value, meta) => Text(
              value.toInt().toString(),
              style: TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.textSub),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: interval,
            reservedSize: 24,
            getTitlesWidget: (value, meta) {
              final label = labels[value.toInt()];
              if (label == null) return const SizedBox.shrink();
              return Text(
                label,
                style: TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.textSub),
              );
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          color: XgTheme.primary,
          barWidth: 3,
          dotData: FlDotData(
            show: true,
            getDotPainter: (spot, percent, barData, index) =>
                FlDotCirclePainter(
              radius: 4,
              color: XgTheme.moodColor(spot.y.round()),
              strokeWidth: 2,
              strokeColor: XgTheme.surface,
            ),
          ),
          belowBarData: BarAreaData(
            show: true,
            color: XgTheme.primary.withValues(alpha: 0.12),
          ),
        ),
      ],
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => XgTheme.primary,
          getTooltipItems: (spots) => spots
              .map(
                (s) =>                   LineTooltipItem(
                    '${labels[s.x.toInt()] ?? ''}　${s.y.toStringAsFixed(1)} 分',
                    TextStyle(color: XgTheme.onPrimary, fontSize: XgTheme.fontCaption),
                  ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _RangeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RangeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: XgTheme.fontBody,
        color: selected ? XgTheme.onPrimary : XgTheme.textSub,
      ),
      selectedColor: XgTheme.primary,
      backgroundColor: XgTheme.chipBg,
      side: BorderSide(color: selected ? XgTheme.primary : XgTheme.divider),
      onSelected: (_) => onTap(),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final AppState state;

  const _SummaryRow({required this.state});

  @override
  Widget build(BuildContext context) {
    final diaries = state.diaries;
    final avg = diaries.isEmpty
        ? 0.0
        : diaries.map((d) => d.moodScore).reduce((a, b) => a + b) /
            diaries.length;
    return Row(
      children: [
        Expanded(
          child: _Metric(value: '${diaries.length}', label: '累计日记'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Metric(
              value: diaries.isEmpty ? '—' : avg.toStringAsFixed(1),
              label: '平均情绪'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Metric(value: '${state.streakDays}', label: '连续天数'),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  final String value;
  final String label;

  const _Metric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: XgTheme.fontPageTitle,
                fontWeight: FontWeight.w700,
                color: XgTheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
            ),
          ],
        ),
    );
  }
}
