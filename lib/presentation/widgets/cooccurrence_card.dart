import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/self_understanding.dart';
import '../../core/theme.dart';
import 'xg_page.dart';

/// 情绪—场景共现复盘卡（V3.5）：纯本地统计，最多 3 条，不下结论。
class CooccurrenceCard extends StatelessWidget {
  final List<CoOccurrence> items;

  /// 兼容旧调用：传入时仍在卡头显示「一分钟小课」入口；
  /// 洞察页已把一分钟小课独立到页首，因此这里不再重复放按钮。
  final VoidCallback? onOpenLesson;

  const CooccurrenceCard({
    super.key,
    required this.items,
    this.onOpenLesson,
  });

  @override
  Widget build(BuildContext context) {
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.insights_outlined,
                    size: 18, color: XgTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '读懂自己 · 场景与情绪',
                    style: TextStyle(
                        fontSize: XgTheme.fontSectionTitle,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                ),
                if (onOpenLesson != null)
                  TextButton.icon(
                    onPressed: onOpenLesson,
                    icon: const Icon(Icons.menu_book_outlined, size: 15),
                    label: const Text('一分钟小课',
                        style: TextStyle(fontSize: XgTheme.fontBody)),
                    style: TextButton.styleFrom(
                      foregroundColor: XgTheme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(48, 48),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '同一种搭配至少出现 2 次、且占该场景记录一半以上才展示，只读本机记录',
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: XgTheme.primarySoft.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                ),
                child: Text(
                  '再多记几天，这里会慢慢出现：哪些日常场景最容易牵动你的情绪。',
                  style: TextStyle(
                      fontSize: XgTheme.fontBody, height: 1.45, color: XgTheme.textSub),
                ),
              )
            else
              for (final item in items) ...[
                _CooccurrenceRow(item: item),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 4),
            Text(
              '这只是记录里的共现，不是因果，也不构成诊断，供你温柔参考。',
              style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
            ),
          ],
        ),
      );
  }
}

class _CooccurrenceRow extends StatelessWidget {
  final CoOccurrence item;

  const _CooccurrenceRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final color = EmotionCatalog.colorOf(item.emotion);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: XgTheme.background,
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
        border: Border.all(color: XgTheme.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              item.sentence,
              style: TextStyle(
                  fontSize: XgTheme.fontBody, height: 1.55, color: XgTheme.textMain),
            ),
          ),
        ],
      ),
    );
  }
}
