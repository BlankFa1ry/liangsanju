import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/self_understanding.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analysis_card.dart';
import '../widgets/cooccurrence_card.dart';
import '../widgets/emotion_lesson_sheet.dart';

/// 洞察页：读懂自己（本地场景与情绪共现、一分钟小课） + 周报 + 逐篇解读回看。
class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  bool _generating = false;

  static String _weekRange(int weekStart) {
    final start = DateTime.fromMillisecondsSinceEpoch(weekStart);
    final end = start.add(const Duration(days: 6));
    return '${start.month}月${start.day}日–${end.month}月${end.day}日';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppState state,
    WeeklyReport report,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这份周报？'),
        content: Text('${_weekRange(report.weekStart)} 的周报将被移除，日记不受影响。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: XgTheme.danger)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await state.deleteWeeklyReport(report.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('周报已删除')),
      );
    }
  }

  Future<void> _generateReport(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('生成本周情绪周报？'),
        content: Text(
          '将把本周（周一至今）日记摘要（每条最多 80 字）发送到你配置的接口：\n'
          '${state.aiConfig.completionsUrl}\n\n'
          '同一周重复生成会覆盖旧版周报；未配置接口时仅生成本地统计周报，不联网。',
          style: const TextStyle(fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('授权并生成'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    setState(() => _generating = true);
    var dialogOpen = false;
    try {
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Dialog(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 32, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: XgTheme.primary),
                SizedBox(height: 16),
                Text('正在整理这一周的心情…', style: TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ),
      );
      dialogOpen = true;
      final report = await state.generateWeeklyReport();
      if (context.mounted && dialogOpen) {
        Navigator.pop(context);
        dialogOpen = false;
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('周报已生成：${report.summary}')),
      );
    } finally {
      if (context.mounted && dialogOpen) Navigator.pop(context);
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        if (state.loading) {
          return const Center(
            child: CircularProgressIndicator(color: XgTheme.primary),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            // V3.5 信息层级：先「读懂自己」，再「周报」，最后「逐篇回看」。
            CooccurrenceCard(
              items: SelfUnderstanding.coOccurrences(state.diaries),
              onOpenLesson: () => showEmotionLessonSheet(
                context,
                lessons: SelfUnderstanding.lessons(state.diaries),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.summarize_outlined,
                            color: XgTheme.primary),
                        const SizedBox(width: 8),
                        const Text(
                          '情绪周报',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: XgTheme.textMain),
                        ),
                        const Spacer(),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: XgTheme.primarySoft,
                            foregroundColor: XgTheme.primary,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                          ),
                          onPressed:
                              _generating ? null : () => _generateReport(context, state),
                          child: const Text('生成本周总结',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '按自然周由本地统计篇数与均分；只有授权后才把摘要发给自配接口润色，不授权则绝不联网。',
                      style: TextStyle(fontSize: 11, color: XgTheme.textSub),
                    ),
                  ],
                ),
              ),
            ),
            for (final report in state.weeklyReports) ...[
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_weekRange(report.weekStart)}'
                              ' · ${report.diaryCount} 篇 · 均分 ${report.averageMood.toStringAsFixed(1)}',
                              style: const TextStyle(
                                  fontSize: 11, color: XgTheme.textSub),
                            ),
                          ),
                          IconButton(
                            tooltip: '删除这份周报',
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: XgTheme.textSub),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _confirmDelete(context, state, report),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        report.summary,
                        style: const TextStyle(
                            fontSize: 14, height: 1.6, color: XgTheme.textMain),
                      ),
                      if (report.highlight.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '✨ ${report.highlight}',
                          style: const TextStyle(
                              fontSize: 13, height: 1.5, color: XgTheme.primary),
                        ),
                      ],
                      if (report.suggestion.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '建议：${report.suggestion}',
                          style: const TextStyle(
                              fontSize: 13, height: 1.5, color: XgTheme.textSub),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '逐篇解读回看',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain),
              ),
            ),
            const SizedBox(height: 8),
            if (state.analyses.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    '还没有逐篇解读。在时间轴任意日记点「读懂这篇」，本地引擎会给出白话解释。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: XgTheme.textSub),
                  ),
                ),
              )
            else
              for (final item in state.analyses) ...[
                Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('M月d日 HH:mm').format(
                            DateTime.fromMillisecondsSinceEpoch(item.createdAt),
                          ),
                          style: const TextStyle(
                              fontSize: 11, color: XgTheme.textSub),
                        ),
                        if (state.diaries
                            .where((d) => d.id == item.diaryId)
                            .isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            state.diaries
                                .firstWhere((d) => d.id == item.diaryId)
                                .content,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: XgTheme.textSub,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        AnalysisCard(analysis: item),
                      ],
                    ),
                  ),
                ),
              ],
          ],
        );
      },
    );
  }
}
