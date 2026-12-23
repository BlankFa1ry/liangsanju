import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analyze_dialog.dart';
import 'editor_page.dart';

/// 无 locale 依赖的中文月日格式，避免 release 包出现 LocaleDataException 灰屏。
String _monthDay(DateTime time) => '${time.month}月${time.day}日';

/// 时间轴首页：顶部今日心语 + 情绪/标签筛选 + 日记时间轴。
class TimelinePage extends StatelessWidget {
  const TimelinePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        if (state.loading) {
          return const Center(
            child: CircularProgressIndicator(color: XgTheme.primary),
          );
        }
        final diaries = state.filteredDiaries;
        return ListView(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 96),
          children: [
            _DailyQuoteCard(state: state),
            _FilterBar(state: state),
            if (diaries.isEmpty)
              _EmptyView(
                hasFilter: state.moodFilter != null ||
                    state.tagFilter != null ||
                    state.emotionFilter != null,
              )
            else
              for (final diary in diaries)
                _DiaryTile(
                  diary: diary,
                  hasAnalysis: state.analysisFor(diary.id) != null,
                  state: state,
                ),
          ],
        );
      },
    );
  }
}

/// 打开 APP 主屏即见的温柔提醒（点击换一句，同步桌面小组件）。
class _DailyQuoteCard extends StatelessWidget {
  final AppState state;

  const _DailyQuoteCard({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            XgTheme.primary.withValues(alpha: 0.14),
            const Color(0xFFF5E9D6).withValues(alpha: 0.45),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: XgTheme.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.auto_awesome_outlined,
              size: 18, color: XgTheme.primary.withValues(alpha: 0.85)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '今日心语 · ${_monthDay(DateTime.now())}',
                  style: const TextStyle(
                      fontSize: 11, color: XgTheme.textSub),
                ),
                const SizedBox(height: 4),
                Text(
                  state.todayQuote,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: XgTheme.textMain,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '换一句',
            icon: const Icon(Icons.refresh, size: 18, color: XgTheme.primary),
            onPressed: () => state.nextQuote(),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final AppState state;

  const _FilterBar({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      color: XgTheme.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _Chip(
                  label: '全部',
                  selected: state.moodFilter == null,
                  onTap: () => state.setMoodFilter(null),
                ),
                for (var score = 1; score <= 5; score++)
                  _Chip(
                    label: XgConstants.moodLabels[score] ?? '',
                    dot: XgTheme.moodColor(score),
                    selected: state.moodFilter == score,
                    onTap: () => state.setMoodFilter(
                      state.moodFilter == score ? null : score,
                    ),
                  ),
              ],
            ),
          ),
          if (state.diaries.any((d) => d.emotions.isNotEmpty)) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _Chip(
                    label: '全部情绪',
                    selected: state.emotionFilter == null,
                    small: true,
                    onTap: () => state.setEmotionFilter(null),
                  ),
                  for (final e in EmotionCatalog.all)
                    _Chip(
                      label: e.label,
                      dot: e.color,
                      small: true,
                      selected: state.emotionFilter == e.key,
                      onTap: () => state.setEmotionFilter(
                        state.emotionFilter == e.key ? null : e.key,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (state.allTags.isNotEmpty) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tag in state.allTags)
                    _Chip(
                      label: '#$tag',
                      selected: state.tagFilter == tag,
                      small: true,
                      onTap: () => state.setTagFilter(
                        state.tagFilter == tag ? null : tag,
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

class _Chip extends StatelessWidget {
  final String label;
  final Color? dot;
  final bool selected;
  final bool small;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dot,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
            ],
            Text(label),
          ],
        ),
        selected: selected,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        labelStyle: TextStyle(
          fontSize: small ? 11 : 12,
          color: selected ? Colors.white : XgTheme.textSub,
        ),
        selectedColor: XgTheme.primary,
        backgroundColor: XgTheme.surface,
        side: BorderSide(color: selected ? XgTheme.primary : XgTheme.divider),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _DiaryTile extends StatelessWidget {
  final Diary diary;
  final bool hasAnalysis;
  final AppState state;

  const _DiaryTile({
    required this.diary,
    required this.hasAnalysis,
    required this.state,
  });

  String _dateLabel(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return '今天 ${DateFormat('HH:mm').format(time)}';
    if (diff == 1) return '昨天 ${DateFormat('HH:mm').format(time)}';
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return '${_monthDay(time)} 周${weekdays[time.weekday - 1]} '
        '${DateFormat('HH:mm').format(time)}';
  }

  @override
  Widget build(BuildContext context) {
    final color = XgTheme.moodColor(diary.moodScore);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(
                  '${XgConstants.moodLabels[diary.moodScore]} · ${_dateLabel(diary.createdTime)}',
                  style: const TextStyle(fontSize: 12, color: XgTheme.textSub),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EditorPage(diary: diary),
                        ),
                      );
                    } else if (action == 'delete') {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('删除这篇日记？'),
                          content: const Text('删除后无法恢复，相关分析记录也会一并移除。'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('取消'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text(
                                '删除',
                                style: TextStyle(color: XgTheme.danger),
                              ),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) await state.deleteDiary(diary.id);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('编辑')),
                    PopupMenuItem(value: 'delete', child: Text('删除')),
                  ],
                  child: const Icon(Icons.more_horiz,
                      size: 20, color: XgTheme.textSub),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              diary.content,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                height: 1.65,
                color: XgTheme.textMain,
              ),
            ),
            if (diary.emotions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: diary.emotions
                    .map(
                      (key) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: EmotionCatalog.colorOf(key)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          EmotionCatalog.labelOf(key),
                          style: TextStyle(
                            fontSize: 11,
                            color: EmotionCatalog.colorOf(key),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (diary.tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: diary.tags
                    .map(
                      (t) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: XgTheme.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '#$t',
                          style: const TextStyle(
                            fontSize: 11,
                            color: XgTheme.primary,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 8),
            const Divider(height: 1, color: XgTheme.divider),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => showAnalyzeFlow(context, diary),
                  icon: Icon(
                    hasAnalysis ? Icons.refresh : Icons.auto_awesome_outlined,
                    size: 16,
                  ),
                  label: Text(
                    hasAnalysis ? '重新解读' : 'AI 解读',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (hasAnalysis)
                  const Text(
                    '已有解读',
                    style: TextStyle(fontSize: 11, color: XgTheme.primary),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final bool hasFilter;

  const _EmptyView({required this.hasFilter});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasFilter ? Icons.filter_alt_off_outlined : Icons.notes_outlined,
            size: 52,
            color: XgTheme.primary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            hasFilter ? '没有符合条件的日记' : '还没写下第一篇',
            style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: XgTheme.textMain),
          ),
          const SizedBox(height: 8),
          Text(
            hasFilter
                ? '试试清除筛选条件'
                : '今天的心情是什么样子？哪怕只写一句话，也是好好照顾自己的开始。',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 13, height: 1.6, color: XgTheme.textSub),
          ),
        ],
      ),
    );
  }
}
