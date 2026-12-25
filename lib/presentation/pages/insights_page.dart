import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/motion.dart';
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

  /// 当前自然周（周一至周日）的显示区间，避免「本周」含糊不清。
  static String _currentWeekRange() {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    return _weekRange(monday.millisecondsSinceEpoch);
  }

  static String _weekTag(int weekStart) {
    final now = DateTime.now();
    final thisMonday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final target = DateTime.fromMillisecondsSinceEpoch(weekStart);
    final diff = thisMonday.difference(target).inDays ~/ 7;
    if (diff == 0) return '本周';
    if (diff == 1) return '上周';
    return '';
  }

  /// 把逐篇解读按自然周（周一为起点）分组，最新周在前。
  static List<(int, List<AiAnalysis>)> _groupAnalysesByWeek(
      List<AiAnalysis> analyses) {
    final map = <int, List<AiAnalysis>>{};
    for (final item in analyses) {
      final time = DateTime.fromMillisecondsSinceEpoch(item.createdAt);
      final monday = DateTime(time.year, time.month, time.day)
          .subtract(Duration(days: time.weekday - 1));
      map.putIfAbsent(monday.millisecondsSinceEpoch, () => []).add(item);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in keys) (k, map[k]!)];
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
          '本周指 ${_currentWeekRange()}（周一至周日），'
          '将把本周已写日记的摘要（每条最多 80 字）发送到你配置的接口：\n'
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
        final weeks = _groupAnalysesByWeek(state.analyses);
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
                    Text(
                      '本周指周一至周日（${_currentWeekRange()}），'
                      '按本地统计篇数与均分；只有授权后才把摘要发给自配接口润色，'
                      '不授权则绝不联网。同一周重复生成会覆盖旧版。',
                      style: const TextStyle(fontSize: 11, color: XgTheme.textSub),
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
                              '${_weekTag(report.weekStart).isEmpty ? '' : ' · ${_weekTag(report.weekStart)}'}'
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
              for (var i = 0; i < weeks.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                _InsightWeekGroup(
                  key: ValueKey<int>(weeks[i].$1),
                  weekStart: weeks[i].$1,
                  items: weeks[i].$2,
                  diaries: state.diaries,
                  initiallyExpanded: i == 0,
                  weekRange: _weekRange(weeks[i].$1),
                  weekTag: _weekTag(weeks[i].$1),
                ),
              ],
          ],
        );
      },
    );
  }
}

/// V3.7：洞察页逐篇解读按周折叠，默认展开最近一周，避免长列表一路下滑。
class _InsightWeekGroup extends StatefulWidget {
  final int weekStart;
  final List<AiAnalysis> items;
  final List<Diary> diaries;
  final bool initiallyExpanded;
  final String weekRange;
  final String weekTag;

  const _InsightWeekGroup({
    super.key,
    required this.weekStart,
    required this.items,
    required this.diaries,
    required this.initiallyExpanded,
    required this.weekRange,
    required this.weekTag,
  });

  @override
  State<_InsightWeekGroup> createState() => _InsightWeekGroupState();
}

class _InsightWeekGroupState extends State<_InsightWeekGroup> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.date_range_outlined,
                    size: 15, color: XgTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.weekRange}'
                    '${widget.weekTag.isEmpty ? '' : ' · ${widget.weekTag}'}'
                    ' · ${widget.items.length} 篇解读',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: XgMotion.duration(context, XgMotion.fast),
                  child: const Icon(Icons.keyboard_arrow_down,
                      size: 18, color: XgTheme.textSub),
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          for (final item in widget.items) ...[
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
                    if (widget.diaries
                        .where((d) => d.id == item.diaryId)
                        .isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        widget.diaries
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
  }
}
