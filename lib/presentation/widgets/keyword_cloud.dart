import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'xg_page.dart';

/// 日记关键词云：按词频调整字号与颜色深浅。
class KeywordCloud extends StatelessWidget {
  final Map<String, int> keywords;

  const KeywordCloud({super.key, required this.keywords});

  @override
  Widget build(BuildContext context) {
    final max = keywords.values.isEmpty ? 1 : keywords.values.reduce((a, b) => a > b ? a : b);
    return XgCard(padding: EdgeInsets.zero, 
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '日记关键词云',
              style: TextStyle(
                  fontSize: XgTheme.fontSectionTitle,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain),
            ),
            const SizedBox(height: 6),
            Text(
              '本地离线提取，不上传任何文本',
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
            ),
            const SizedBox(height: 14),
            if (keywords.isEmpty)
              Text(
                '多写几篇日记后，常出现的词会在这里聚成云',
                style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: keywords.entries.map((e) {
                  final ratio = e.value / max;
                  final fontSize = 12.0 + ratio * 11;
                  final color = Color.lerp(
                    XgTheme.textSub,
                    XgTheme.primary,
                    ratio.clamp(0.0, 1.0),
                  )!;
                  return Text(
                    e.key,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: ratio > 0.6 ? FontWeight.w700 : FontWeight.w500,
                      color: color,
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}
