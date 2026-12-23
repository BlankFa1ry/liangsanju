import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';

/// Russell(1980) 情感环形模型二维散点图：X=Valence 效价，Y=Arousal 唤醒度。
class CircumplexChart extends StatelessWidget {
  final List<Diary> diaries;

  const CircumplexChart({super.key, required this.diaries});

  @override
  Widget build(BuildContext context) {
    final points = diaries
        .where((d) => d.valence != null || d.arousal != null)
        .toList();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '情绪坐标雷达（Valence × Arousal）',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain),
              ),
            ),
            const SizedBox(height: 4),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '横轴：不悦 → 愉悦　纵轴：平静 → 激动',
                style: TextStyle(fontSize: 11, color: XgTheme.textSub),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 230,
              child: points.isEmpty
                  ? const Center(
                      child: Text('记录心情后，这里会显示二维情绪坐标',
                          style: TextStyle(
                              fontSize: 12, color: XgTheme.textSub)),
                    )
                  : ScatterChart(
                      ScatterChartData(
                        minX: 0,
                        maxX: 100,
                        minY: 0,
                        maxY: 100,
                        gridData: FlGridData(
                          show: true,
                          drawHorizontalLine: true,
                          drawVerticalLine: true,
                          horizontalInterval: 25,
                          verticalInterval: 25,
                          getDrawingHorizontalLine: (_) => const FlLine(
                              color: XgTheme.divider, strokeWidth: 1),
                          getDrawingVerticalLine: (_) => const FlLine(
                              color: XgTheme.divider, strokeWidth: 1),
                        ),
                        borderData: FlBorderData(
                          show: true,
                          border: Border.all(color: XgTheme.divider),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 25,
                              reservedSize: 28,
                              getTitlesWidget: (v, _) => Text(
                                v.toInt().toString(),
                                style: const TextStyle(
                                    fontSize: 10, color: XgTheme.textSub),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 25,
                              reservedSize: 24,
                              getTitlesWidget: (v, _) => Text(
                                v.toInt().toString(),
                                style: const TextStyle(
                                    fontSize: 10, color: XgTheme.textSub),
                              ),
                            ),
                          ),
                        ),
                        scatterSpots: points
                            .map(
                              (d) => ScatterSpot(
                              (d.valence ?? 50).toDouble(),
                              (d.arousal ?? 45).toDouble(),
                                dotPainter: FlDotCirclePainter(
                                  radius: 6,
                                  color: d.emotions.isEmpty
                                      ? XgTheme.primary
                                      : EmotionCatalog.colorOf(d.emotions.first),
                                  strokeWidth: 1,
                                  strokeColor: XgTheme.surface,
                                ),
                              ),
                            )
                            .toList(),
                        scatterTouchData: ScatterTouchData(
                          touchTooltipData: ScatterTouchTooltipData(
                            getTooltipItems: (spot) => ScatterTooltipItem(
                              '效价 ${spot.x.toInt()} · 唤醒 ${spot.y.toInt()}',
                              textStyle: const TextStyle(
                                  color: Colors.white, fontSize: 11),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: const [
                _Quadrant('左上 · 紧张/焦虑', '不悦 + 高激活'),
                _Quadrant('右上 · 愉悦/兴奋', '愉悦 + 高激活'),
                _Quadrant('左下 · 低落/疲惫', '不悦 + 低激活'),
                _Quadrant('右下 · 平静/放松', '愉悦 + 低激活'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Quadrant extends StatelessWidget {
  final String title;
  final String subtitle;

  const _Quadrant(this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: XgTheme.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$title（$subtitle）',
        style: const TextStyle(fontSize: 10, color: XgTheme.textSub),
      ),
    );
  }
}
