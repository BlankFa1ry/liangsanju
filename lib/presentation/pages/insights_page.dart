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
import '../widgets/xg_button.dart';
import '../widgets/xg_page.dart';
import '../widgets/emotion_lesson_sheet.dart';
import 'phase_profile_page.dart';

import '../widgets/xg_toast.dart';
/// 洞察页（V1.1.1 整理版）：
/// 自上而下：① 一分钟小课（置顶入口）→ ② 读懂自己：这一阶段的你 + 场景与情绪
/// → ③ 每周回顾：情绪周报 → ④ 按周回看 → ⑤ 带去求助（收在页尾）。
/// 功能、数据来源和内部逻辑与之前完全一致。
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
      showXgToast(context, '周报已删除');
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
      showXgToast(context, '周报已生成：${report.summary}');
    } finally {
      if (context.mounted && dialogOpen) Navigator.pop(context);
      if (mounted) setState(() => _generating = false);
    }
  }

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
        final profile = state.phaseProfile;
        final buckets = _groupByWeek(state.weeklyReports, state.analyses);
        return XgPage(
          title: '洞察',
          subtitle: '慢慢看懂自己的情绪线索',
          child: ListView(
            physics: XgMotion.listPhysics,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 136),
            children: [
              XgEntrance(
                order: 0,
                child: _LessonEntryCard(
                  lessons: SelfUnderstanding.lessons(state.diaries),
                ),
              ),
              const SizedBox(height: 14),
              const XgEntrance(
                order: 1,
                child: _SectionLabel(icon: Icons.explore_outlined, text: '读懂自己'),
              ),
              const SizedBox(height: 10),
              // V3.8.1：不新增底部 Tab，从洞察页顶部进入「这一阶段的你」二级页。
              XgEntrance(
                order: 2,
                child: _PhaseEntryCard(
                  summary: profile.summary,
                  diaryCount: profile.diaryCount,
                  isMature: profile.isMature,
                  rangeLabel: profile.rangeLabel,
                  onOpen: () => Navigator.push<void>(
                    context,
                    XgPageRoute(builder: (_) => const PhaseProfilePage()),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              XgEntrance(
                order: 3,
                child: CooccurrenceCard(
                  items: SelfUnderstanding.coOccurrences(state.diaries),
                ),
              ),
              const SizedBox(height: 16),
              const XgEntrance(
                order: 4,
                child: _SectionLabel(
                    icon: Icons.event_note_outlined, text: '每周回顾'),
              ),
              const SizedBox(height: 8),
              XgEntrance(
                order: 4,
                child: XgCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: XgTheme.primarySoft,
                              borderRadius:
                                  BorderRadius.circular(XgTheme.radiusSmall),
                            ),
                            child: Icon(Icons.summarize_outlined,
                                size: 18, color: XgTheme.primary),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              '情绪周报',
                              style: TextStyle(
                                  fontSize: XgTheme.fontSectionTitle,
                                  fontWeight: FontWeight.w700,
                                  color: XgTheme.textMain),
                            ),
                          ),
                          const SizedBox(width: 8),
                          XgButton(
                            label: _generating ? '正在生成…' : '生成本周总结',
                            variant: XgButtonVariant.tonal,
                            height: 40,
                            onPressed: _generating
                                ? null
                                : () => _generateReport(context, state),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '本周指周一至周日（${_currentWeekRange()}），'
                        '按本地统计篇数与均分；只有授权后才把摘要发给自配接口润色，'
                        '不授权则绝不联网。同一周重复生成会覆盖旧版。',
                        style: TextStyle(
                            fontSize: XgTheme.fontLabel,
                            height: 1.5,
                            color: XgTheme.textSub),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const XgEntrance(
                order: 4,
                child: _SectionLabel(
                    icon: Icons.date_range_outlined, text: '按周回看'),
              ),
              const SizedBox(height: 8),
              if (buckets.isEmpty)
                XgEntrance(
                  order: 4,
                  child: XgCard(
                    margin: EdgeInsets.zero,
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      '还没有周报或逐篇解读。在时间轴任意日记点「读懂这篇」，或在上方生成本周总结。',
                      style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          height: 1.6,
                          color: XgTheme.textSub),
                    ),
                  ),
                )
              else
                for (var i = 0; i < buckets.length; i++)
                  XgEntrance(
                    order: 4,
                    child: _InsightWeekGroup(
                      key: ValueKey<int>(buckets[i].weekStart),
                      bucket: buckets[i],
                      diaries: state.diaries,
                      initiallyExpanded: i == 0,
                      weekRange: _weekRange(buckets[i].weekStart),
                      weekTag: _weekTag(buckets[i].weekStart),
                      onDeleteReport: (report) =>
                          _confirmDelete(context, state, report),
                    ),
                  ),
              const SizedBox(height: 10),
              const XgEntrance(
                order: 4,
                child: _SectionLabel(
                    icon: Icons.description_outlined, text: '带去求助'),
              ),
              const SizedBox(height: 10),
              // P2 · 给医生看的一页纸：低频工具收在页尾，L0 内容入口不奖励化。
              const XgEntrance(order: 4, child: DoctorOnePageEntryCard()),
            ],
          ),
        );
      },
    );
  }
}

/// 页首「一分钟小课」独立入口：4 张本地生成的 1 分钟情绪科普卡。
class _LessonEntryCard extends StatelessWidget {
  final List<LessonCard> lessons;

  const _LessonEntryCard({required this.lessons});

  @override
  Widget build(BuildContext context) {
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () => showEmotionLessonSheet(context, lessons: lessons),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: XgTheme.tileMintBg,
              borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            ),
            child: Icon(Icons.menu_book_outlined,
                size: 21, color: XgTheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '一分钟小课',
                  style: TextStyle(
                    fontSize: XgTheme.fontSectionTitle,
                    fontWeight: FontWeight.w700,
                    color: XgTheme.textMain,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '4 张白话小卡片，1 分钟认识自己的情绪 · 本地生成',
                  style: TextStyle(
                    fontSize: XgTheme.fontLabel,
                    height: 1.4,
                    color: XgTheme.textSub,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded,
              size: 22, color: XgTheme.textSub),
        ],
      ),
    );
  }
}

/// 洞察页分区小标题：小图标胶囊 + 标题，和卡片保持同一节奏。
class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String text;

  const _SectionLabel({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: XgTheme.primary),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
              fontSize: XgTheme.fontBody,
              fontWeight: FontWeight.w700,
              color: XgTheme.textMain),
        ),
      ],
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
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: XgTheme.primarySoft,
                  borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                ),
                child: Icon(Icons.auto_graph_outlined,
                    size: 18, color: XgTheme.primary),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '这一阶段的你',
                  style: TextStyle(
                      fontSize: XgTheme.fontSectionTitle,
                      fontWeight: FontWeight.w700,
                      color: XgTheme.textMain),
                ),
              ),
              if (isMature)
                Text(
                  rangeLabel,
                  style: TextStyle(
                      fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded,
                  size: 20, color: XgTheme.textSub),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isMature
                ? summary
                : '最近 28 天已记录 $diaryCount 篇，'
                    '再写 ${PhaseProfile.minDiaries - diaryCount} 篇，'
                    '就能看到这一阶段的自己。',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: XgTheme.fontBody, height: 1.45, color: XgTheme.textSub),
          ),
        ],
      ),
    );
  }
}

/// V3.8.1：按自然周折叠，组内先周报、再当周逐篇解读。
/// V1.0.2：整组收进一张 XgCard，去掉卡片套卡片的杂乱感。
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
    return XgCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(XgTheme.radiusCard),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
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
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: XgMotion.duration(context, XgMotion.fast),
                    child: Icon(Icons.keyboard_arrow_down_rounded,
                        size: 20, color: XgTheme.textSub),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (report != null)
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 14),
                      decoration: BoxDecoration(
                        color: XgTheme.background,
                        borderRadius:
                            BorderRadius.circular(XgTheme.radiusSmall + 4),
                      ),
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
                                      fontSize: XgTheme.fontLabel,
                                      fontWeight: FontWeight.w600,
                                      color: XgTheme.textSub),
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
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              report.summary,
                              style: TextStyle(
                                  fontSize: XgTheme.fontBody,
                                  height: 1.6,
                                  color: XgTheme.textMain),
                            ),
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
                  for (final item in analyses) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: XgTheme.background,
                        borderRadius:
                            BorderRadius.circular(XgTheme.radiusSmall + 4),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat('M月d日 HH:mm').format(
                              DateTime.fromMillisecondsSinceEpoch(item.createdAt),
                            ),
                            style: TextStyle(
                                fontSize: XgTheme.fontLabel,
                                color: XgTheme.textSub),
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
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
