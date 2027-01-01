import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/theme.dart';
import 'xg_page.dart';
import '../../domain/entities.dart';

/// 情绪坐标图：横轴「不悦 → 愉悦」，纵轴「平静 → 激动」。
/// V3.8.4：弱化网格与刻度、加四象限淡底与白话标签、数据点加描边，去「表格感」。
class CircumplexChart extends StatelessWidget {
  final List<Diary> diaries;

  const CircumplexChart({super.key, required this.diaries});

  @override
  Widget build(BuildContext context) {
    final points = diaries
        .where((d) => d.valence != null || d.arousal != null)
        .toList();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: '情绪坐标图，横轴从不悦到愉悦，纵轴从平静到激动，共 ${points.length} 个记录点',
      child: XgCard(padding: EdgeInsets.zero, 
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '情绪坐标图',
                  style: TextStyle(
                      fontSize: XgTheme.fontSectionTitle,
                      fontWeight: FontWeight.w600,
                      color: XgTheme.textMain),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '横轴：不悦 → 愉悦　纵轴：平静 → 激动',
                  style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 230,
                child: points.isEmpty
                    ? Center(
                        child: Text('记录心情后，这里会显示情绪坐标',
                            style: TextStyle(
                                fontSize: XgTheme.fontBody, color: XgTheme.textSub)),
                      )
                    : Stack(
                        children: [
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 30, bottom: 24),
                              child: CustomPaint(painter: _QuadrantPainter()),
                            ),
                          ),
                          ScatterChart(
                            ScatterChartData(
                              minX: 0,
                              maxX: 100,
                              minY: 0,
                              maxY: 100,
                              gridData: FlGridData(
                                show: true,
                                drawHorizontalLine: true,
                                drawVerticalLine: true,
                                horizontalInterval: 50,
                                verticalInterval: 50,
                                getDrawingHorizontalLine: (_) => FlLine(
                                    color: XgTheme.divider.withValues(alpha: 0.65),
                                    strokeWidth: 0.8),
                                getDrawingVerticalLine: (_) => FlLine(
                                    color: XgTheme.divider.withValues(alpha: 0.65),
                                    strokeWidth: 0.8),
                              ),
                              borderData: FlBorderData(
                                show: true,
                                border: Border.all(
                                    color: XgTheme.divider.withValues(alpha: 0.7)),
                              ),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    interval: 50,
                                    reservedSize: 30,
                                    getTitlesWidget: (v, _) => Text(
                                      v == 0 ? '平静' : (v == 100 ? '激动' : ''),
                                      style: TextStyle(
                                          fontSize: XgTheme.fontCaption,
                                          color: XgTheme.textSub),
                                    ),
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    interval: 50,
                                    reservedSize: 24,
                                    getTitlesWidget: (v, _) => Text(
                                      v == 0 ? '不悦' : (v == 100 ? '愉悦' : ''),
                                      style: TextStyle(
                                          fontSize: XgTheme.fontCaption,
                                          color: XgTheme.textSub),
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
                                        strokeWidth: 2,
                                        strokeColor: XgTheme.surface,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              scatterTouchData: ScatterTouchData(
                                touchTooltipData: ScatterTouchTooltipData(
                                  getTooltipColor: (_) => XgTheme.primary,
                                  getTooltipItems: (spot) => ScatterTooltipItem(
                                    '愉悦度 ${spot.x.toInt()} · 身体节奏 ${spot.y.toInt()}',
                                    textStyle: TextStyle(
                                        color: XgTheme.onPrimary,
                                        fontSize: XgTheme.fontCaption),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: const [
                  _Quadrant('紧绷', '不悦 + 节奏快'),
                  _Quadrant('愉悦', '愉悦 + 节奏快'),
                  _Quadrant('低落', '不悦 + 没力气'),
                  _Quadrant('平静', '愉悦 + 比较松弛'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 四象限淡色底：弱化网格，替代 Excel 风格白底方格。
class _QuadrantPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final midX = size.width / 2;
    final midY = size.height / 2;
    final a = XgTheme.current.dark ? 0.10 : 0.14;
    final rects = <Rect, Color>{
      Rect.fromLTWH(0, 0, midX, midY): XgTheme.danger.withValues(alpha: a),
      Rect.fromLTWH(midX, 0, midX, midY): XgTheme.warning.withValues(alpha: a),
      Rect.fromLTWH(0, midY, midX, midY):
          XgTheme.moodColors.first.withValues(alpha: a),
      Rect.fromLTWH(midX, midY, midX, midY): XgTheme.primary.withValues(alpha: a),
    };
    rects.forEach((rect, color) {
      canvas.drawRect(rect, Paint()..color = color);
    });
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _Quadrant extends StatelessWidget {
  final String title;
  final String subtitle;

  const _Quadrant(this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: XgTheme.background,
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
      ),
      child: Text(
        '$title · $subtitle',
        style: TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.textSub),
      ),
    );
  }
}
