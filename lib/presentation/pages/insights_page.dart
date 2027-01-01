import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/motion.dart';
import '../../core/phase_profile.dart';
import '../../core/self_understanding.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analysis_card.dart';
import '../widgets/cooccurrence_card.dart';
import '../widgets/doctor_page.dart';
import '../widgets/xg_page.dart';
import '../widgets/emotion_lesson_sheet.dart';
import 'phase_profile_page.dart';

/// 洞察页：这一阶段的你 + 读懂自己 + 情绪周报 + 按自然周合并的周报与逐篇解读。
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

  static int _mondayOf(int timestamp) {
    final t = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return DateTime(t.year, t.month, t.day)
        .subtract(Duration(days: t.weekday - 1))
        .millisecondsSinceEpoch;
  }

  /// V3.8.1：把周报与当周逐篇解读归入同一个自然周分组，最新周在前。
  static List<_WeekBucket> _groupByWeek(
    List<WeeklyReport> reports,
    List<AiAnalysis> analyses,
  ) {
    final map = <int, _WeekBucket>{};
    for (final r in reports) {
      final key = _mondayOf(r.weekStart);
      map.putIfAbsent(key, () => _WeekBucket(key)).report = r;
    }
    for (final a in analyses) {
      final key = _mondayOf(a.createdAt);
      map.putIfAbsent(key, () => _WeekBucket(key)).analyses.add(a);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in keys) map[k]!];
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
            child: Text('删除', style: TextStyle(color: XgTheme.danger)),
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
          style: const TextStyle(fontSize: XgTheme.fontBody, height: 1.6),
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
        builder: (_) => Dialog(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 32, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: XgTheme.primary),
                SizedBox(height: 16),
                Text('正在整理这一周的心情…', style: TextStyle(fontSize: XgTheme.fontBody)),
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
          return Center(
            child: CircularProgressIndicator(color: XgTheme.primary),
          );
        }
        final profile = state.phaseProfile;
        final buckets = _groupByWeek(state.weeklyReports, state.analyses);
        return XgPage(
          title: '洞察',
          subtitle: '慢慢看懂自己的情绪线索',
          child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 136),
          children: [
            // P2 · 给医生看的一页纸：放在原分析卡之前，L0 内容入口不奖励化。
            const DoctorOnePageEntryCard(),
            // V3.8.1：不新增底部 Tab，从洞察页顶部进入「这一阶段的你」二级页。
            _PhaseEntryCard(
              summary: profile.summary,
              diaryCount: profile.diaryCount,
              isMature: profile.isMature,
              rangeLabel: profile.rangeLabel,
              onOpen: () => Navigator.push<void>(
                context,
                XgPageRoute(builder: (_) => const PhaseProfilePage()),
              ),
            ),
            const SizedBox(height: 12),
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
                        Icon(Icons.summarize_outlined,
                            color: XgTheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          '情绪周报',
                          style: TextStyle(
                              fontSize: XgTheme.fontSectionTitle,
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
                          onPressed: _generating
                              ? null
                              : () => _generateReport(context, state),
                          child: const Text('生成本周总结',
                              style: TextStyle(fontSize: XgTheme.fontBody)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '本周指周一至周日（${_currentWeekRange()}），'
                      '按本地统计篇数与均分；只有授权后才把摘要发给自配接口润色，'
                      '不授权则绝不联网。同一周重复生成会覆盖旧版。'
                      '周报与当周逐篇解读已归入同一周分组。',
                      style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '按周回看',
                style: TextStyle(
                    fontSize: XgTheme.fontBody,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain),
              ),
            ),
            const SizedBox(height: 8),
            if (buckets.isEmpty)
              Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    '还没有周报或逐篇解读。在时间轴任意日记点「读懂这篇」，或在上方生成本周总结。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
                  ),
                ),
              )
            else
              for (var i = 0; i < buckets.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                _InsightWeekGroup(
                  key: ValueKey<int>(buckets[i].weekStart),
                  bucket: buckets[i],
                  diaries: state.diaries,
                  initiallyExpanded: i == 0,
                  weekRange: _weekRange(buckets[i].weekStart),
                  weekTag: _weekTag(buckets[i].weekStart),
                  onDeleteReport: (report) =>
                      _confirmDelete(context, state, report),
                ),
              ],
          ],
        ),
      );
      },
    );
  }
}

class _WeekBucket {
  final int weekStart;
  WeeklyReport? report;
  final List<AiAnalysis> analyses = [];

  _WeekBucket(this.weekStart);
}

class _PhaseEntryCard extends StatelessWidget {
  final String summary;
  final int diaryCount;
  final bool isMature;
  final String rangeLabel;
  final VoidCallback onOpen;

  const _PhaseEntryCard({
    required this.summary,
    required this.diaryCount,
    required this.isMature,
    required this.rangeLabel,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(XgTheme.radiusCard),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_graph_outlined,
                      color: XgTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '这一阶段的你',
                      style: TextStyle(
                          fontSize: XgTheme.fontSectionTitle,
                          fontWeight: FontWeight.w600,
                          color: XgTheme.textMain),
                    ),
                  ),
                  if (isMature)
                    Text(
                      rangeLabel,
                      style:
                          TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                    ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right,
                      size: 18, color: XgTheme.textSub),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isMature
                    ? summary
                    : '最近 28 天已记录 $diaryCount 篇，'
                        '再写 ${PhaseProfile.minDiaries - diaryCount} 篇，'
                        '就能看到这一阶段的自己。',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// V3.8.1：按自然周折叠，组内先周报、再当周逐篇解读。
class _InsightWeekGroup extends StatefulWidget {
  final _WeekBucket bucket;
  final List<Diary> diaries;
  final bool initiallyExpanded;
  final String weekRange;
  final String weekTag;
  final void Function(WeeklyReport) onDeleteReport;

  const _InsightWeekGroup({
    super.key,
    required this.bucket,
    required this.diaries,
    required this.initiallyExpanded,
    required this.weekRange,
    required this.weekTag,
    required this.onDeleteReport,
  });

  @override
  State<_InsightWeekGroup> createState() => _InsightWeekGroupState();
}

class _InsightWeekGroupState extends State<_InsightWeekGroup> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final report = widget.bucket.report;
    final analyses = widget.bucket.analyses;
    final label = [
      if (report != null) '周报',
      if (analyses.isNotEmpty) '${analyses.length} 篇解读',
    ].join(' + ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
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
                    ' · $label',
                    style: TextStyle(
                        fontSize: XgTheme.fontBody,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: XgMotion.duration(context, XgMotion.fast),
                  child: Icon(Icons.keyboard_arrow_down,
                      size: 18, color: XgTheme.textSub),
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          if (report != null)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '本周总结 · ${report.diaryCount} 篇 · 均分 '
                            '${report.averageMood.toStringAsFixed(1)}',
                            style: TextStyle(
                                fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                          ),
                        ),
                        IconButton(
                          tooltip: '删除这份周报',
                          icon: Icon(Icons.delete_outline,
                              size: 18, color: XgTheme.textSub),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => widget.onDeleteReport(report),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      report.summary,
                      style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          height: 1.6,
                          color: XgTheme.textMain),
                    ),
                    if (report.highlight.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '✨ ${report.highlight}',
                        style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            height: 1.5,
                            color: XgTheme.primary),
                      ),
                    ],
                    if (report.suggestion.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '建议：${report.suggestion}',
                        style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            height: 1.5,
                            color: XgTheme.textSub),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          for (final item in analyses) ...[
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
                      style: TextStyle(
                          fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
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
                        style: TextStyle(
                          fontSize: XgTheme.fontBody,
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
      ],
    );
  }
}
