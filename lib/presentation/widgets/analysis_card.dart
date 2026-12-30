import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/self_understanding.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';

/// AI / 本地情绪分析结果卡片（V2：Plutchik 标签 + Russell 二维坐标）。
class AnalysisCard extends StatelessWidget {
  final AiAnalysis analysis;
  final String? fallbackReason;

  const AnalysisCard({
    super.key,
    required this.analysis,
    this.fallbackReason,
  });

  @override
  Widget build(BuildContext context) {
    final isRemote = analysis.source == 'ai';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: XgTheme.primarySoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(XgTheme.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                analysis.emotionLabel,
                style: TextStyle(
                  fontSize: XgTheme.fontSectionTitle,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '强度 ${analysis.intensity}%',
                style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
              ),
              const Spacer(),
              _SourceBadge(isRemote: isRemote),
            ],
          ),
          if (analysis.emotions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: analysis.emotions
                  .map(
                    (key) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: EmotionCatalog.colorOf(key).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                      ),
                      child: Text(
                        EmotionCatalog.labelOf(key),
                        style: TextStyle(
                          fontSize: XgTheme.fontLabel,
                          color: EmotionCatalog.colorOf(key),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (analysis.valence != null || analysis.arousal != null) ...[
            const SizedBox(height: 10),
            // V3.5：把 Russell 二维坐标翻成日常白话，不再让用户先看「效价/唤醒」数字。
            Row(
              children: [
                _PlainAxis(
                  label: '心里',
                  text: SelfUnderstanding.comfortLabel(analysis.valence ?? 50),
                  color: XgTheme.primary,
                ),
                const SizedBox(width: 8),
                _PlainAxis(
                  label: '身体',
                  text: SelfUnderstanding.energyLabel(
                    analysis.arousal ?? 45,
                    valence: analysis.valence ?? 50,
                  ),
                  color: XgTheme.warning,
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            child: LinearProgressIndicator(
              value: analysis.intensity / 100,
              minHeight: 4,
              backgroundColor: XgTheme.divider,
              valueColor: AlwaysStoppedAnimation<Color>(
                isRemote ? XgTheme.primary : XgTheme.warning,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (analysis.empathyText.isNotEmpty) ...[
            Text(
              analysis.empathyText,
              style: TextStyle(
                fontSize: XgTheme.fontBody,
                height: 1.6,
                color: XgTheme.textMain,
              ),
            ),
            const SizedBox(height: 10),
          ],
          // V3.6 核查：无坐标的旧分析不臆造「一句话读懂此刻」，与上方白话维度同口径。
          if (analysis.riskFlag != 1 &&
              (analysis.valence != null || analysis.arousal != null)) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: XgTheme.surface,
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                border: Border.all(color: XgTheme.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.self_improvement_outlined,
                          size: 15, color: XgTheme.primary),
                      const SizedBox(width: 6),
                      Text(
                        '一句话读懂此刻',
                        style: TextStyle(
                            fontSize: XgTheme.fontLabel,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    SelfUnderstanding.oneLine(
                      analysis.valence ?? 50,
                      analysis.arousal ?? 45,
                    ),
                    style: TextStyle(
                        fontSize: XgTheme.fontBody, height: 1.55, color: XgTheme.textMain),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (analysis.suggestionText.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline,
                    size: 16, color: XgTheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    analysis.suggestionText,
                    style: TextStyle(
                      fontSize: XgTheme.fontBody,
                      height: 1.55,
                      color: XgTheme.textMain,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (fallbackReason != null && fallbackReason!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              fallbackReason!,
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.warning),
            ),
          ],
          if (analysis.riskFlag == 1) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: XgTheme.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.favorite_outline,
                      size: 18, color: XgTheme.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '你此刻很重要。如果感到难以承受，请尽快联系身边信任的人，'
                      '或拨打 ${XgConstants.crisisHotline} 获得专业支持。',
                      style: TextStyle(
                        fontSize: XgTheme.fontBody,
                        height: 1.5,
                        color: XgTheme.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlainAxis extends StatelessWidget {
  final String label;
  final String text;
  final Color color;

  const _PlainAxis({
    required this.label,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
        ),
        child: Text(
          '$label：$text',
          style: TextStyle(fontSize: XgTheme.fontLabel, color: color, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  final bool isRemote;

  const _SourceBadge({required this.isRemote});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isRemote
            ? XgTheme.primary.withValues(alpha: 0.14)
            : XgTheme.warning.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
      ),
      child: Text(
        isRemote ? 'AI 解读' : '本地情绪引擎',
        style: TextStyle(
          fontSize: XgTheme.fontCaption,
          color: isRemote ? XgTheme.primary : XgTheme.warning,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
