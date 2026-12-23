import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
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
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                analysis.emotionLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '强度 ${analysis.intensity}%',
                style: const TextStyle(fontSize: 12, color: XgTheme.textSub),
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
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        EmotionCatalog.labelOf(key),
                        style: TextStyle(
                          fontSize: 11,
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
            Row(
              children: [
                _AxisTag(
                  label: '效价',
                  value: analysis.valence ?? 50,
                  color: XgTheme.primary,
                ),
                const SizedBox(width: 10),
                _AxisTag(
                  label: '唤醒',
                  value: analysis.arousal ?? 45,
                  color: XgTheme.warning,
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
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
              style: const TextStyle(
                fontSize: 14,
                height: 1.6,
                color: XgTheme.textMain,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (analysis.suggestionText.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline,
                    size: 16, color: XgTheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    analysis.suggestionText,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      color: XgTheme.textMain,
                    ),
                  ),
                ),
              ],
            ),
          if (fallbackReason != null && fallbackReason!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              fallbackReason!,
              style: const TextStyle(fontSize: 11, color: XgTheme.warning),
            ),
          ],
          if (analysis.riskFlag == 1) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: XgTheme.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.favorite_outline,
                      size: 18, color: XgTheme.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '你此刻很重要。如果感到难以承受，请尽快联系身边信任的人，'
                      '或拨打 ${XgConstants.crisisHotline} 获得专业支持。',
                      style: const TextStyle(
                        fontSize: 12,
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

class _AxisTag extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _AxisTag({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(fontSize: 11, color: color),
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
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isRemote ? 'AI 解读' : '本地情绪引擎',
        style: TextStyle(
          fontSize: 10,
          color: isRemote ? XgTheme.primary : XgTheme.warning,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
