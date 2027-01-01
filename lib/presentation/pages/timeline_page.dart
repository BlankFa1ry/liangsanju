import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/analyze_dialog.dart';
import '../widgets/favorites_sheet.dart';
import '../widgets/personal_quote_sheet.dart';
import '../widgets/today_card.dart';
import '../widgets/xg_blink_star.dart';
import '../widgets/xg_star_icon.dart';
import 'editor_page.dart';
import 'share_card_page.dart';

/// 无 locale 依赖的中文月日格式，避免 release 包出现 LocaleDataException 灰屏。
String _monthDay(DateTime time) => '${time.month}月${time.day}日';

/// 按天分组标题（今天 / 昨天 / 月日 周几），不依赖 intl 本地化。
String _dayHeading(DateTime day) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return '今天 · ${_monthDay(day)}';
  if (diff == 1) return '昨天 · ${_monthDay(day)}';
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '${_monthDay(day)} 周${weekdays[day.weekday - 1]}';
}

class _DayGroupData {
  final DateTime day;
  final List<Diary> diaries;

  const _DayGroupData(this.day, this.diaries);
}

List<_DayGroupData> _groupByDay(List<Diary> diaries) {
  final map = <DateTime, List<Diary>>{};
  for (final d in diaries) {
    final day = DateTime(d.createdTime.year, d.createdTime.month, d.createdTime.day);
    map.putIfAbsent(day, () => []).add(d);
  }
  final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final k in keys) _DayGroupData(k, map[k]!)];
}

/// 时间轴首页：顶部今日心语 + 全文检索 + 情绪/标签筛选 + 按天折叠的日记时间轴。
class TimelinePage extends StatelessWidget {
  const TimelinePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        if (state.loading) {
          return Center(
            child: CircularProgressIndicator(color: XgTheme.primary),
          );
        }
        final diaries = state.filteredDiaries;
        final groups = _groupByDay(diaries);
        return ListView(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 96),
          children: [
            const TodayCard(),
            _DailyQuoteCard(state: state),
            _FilterBar(state: state),
            if (diaries.isEmpty)
              _EmptyView(
                hasFilter: state.hasActiveFilter,
                onStart: () async {
                  await Navigator.push<void>(
                    context,
                    XgPageRoute(builder: (_) => const EditorPage()),
                  );
                },
              )
            else
              for (var i = 0; i < groups.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                _DayGroup(
                  key: ValueKey<String>(
                      '${groups[i].day.millisecondsSinceEpoch}'
                      '-${state.hasActiveFilter}'),
                  data: groups[i],
                  initiallyExpanded: state.hasActiveFilter || i == 0,
                  searchQuery: state.searchQuery,
                  state: state,
                ),
              ],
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
            XgTheme.warmSoft.withValues(alpha: 0.45),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(XgTheme.radiusCard),
        border: Border.all(color: XgTheme.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          XgStarIcon(size: 18, color: XgTheme.primary.withValues(alpha: 0.85)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '今日心语 · ${_monthDay(DateTime.now())}',
                      style: TextStyle(
                          fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                    ),
                    const Spacer(),
                    if (state.isTodayQuotePinned)
                      Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(Icons.push_pin,
                            size: 11, color: XgTheme.primary),
                      ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => showFavoritesSheet(context),
                      child: Text(
                        '收藏夹 ${state.favoriteQuotes.length}',
                        style:
                            TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (state.isTodayQuotePersonal)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bookmark_border,
                            size: 11, color: XgTheme.primary),
                        const SizedBox(width: 3),
                        Text(
                          '来自你写下的话',
                          style: TextStyle(
                              fontSize: XgTheme.fontCaption, color: XgTheme.primary),
                        ),
                      ],
                    ),
                  ),
                AnimatedSwitcher(
                  duration: XgMotion.duration(context, XgMotion.normal),
                  switchInCurve: XgMotion.standard,
                  switchOutCurve: XgMotion.standard,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.08),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Text(
                    state.todayQuote,
                    key: ValueKey<String>(state.todayQuote),
                    style: TextStyle(
                      fontSize: XgTheme.fontBody,
                      height: 1.5,
                      color: XgTheme.textMain,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: state.isTodayQuoteFavorite ? '取消收藏' : '收藏这句',
                icon: Icon(
                  state.isTodayQuoteFavorite ? Icons.star : Icons.star_border,
                  size: 18,
                  color: XgTheme.primary,
                ),
                onPressed: () => state.toggleFavoriteQuote(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(height: 2),
              IconButton(
                tooltip: '换一句',
                icon: Icon(Icons.refresh, size: 18, color: XgTheme.primary),
                onPressed: () => state.nextQuote(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: '做成分享卡',
                icon: Icon(Icons.ios_share, size: 18, color: XgTheme.primary),
                onPressed: () => Navigator.push<void>(
                  context,
                  XgPageRoute(
                    builder: (_) => ShareCardPage(
                      quote: state.todayQuote,
                      personal: state.isTodayQuotePersonal,
                    ),
                  ),
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 全文检索 + 整体心情/标签筛选条（V3.3.2 起不再展示情绪方向行）。
class _FilterBar extends StatefulWidget {
  final AppState state;

  const _FilterBar({required this.state});

  @override
  State<_FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<_FilterBar> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.state.searchQuery);
    _searchCtrl.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(_FilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.searchQuery != _searchCtrl.text) {
      _searchCtrl.text = widget.state.searchQuery;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    // V3.8.2：整体心情筛选上的颜色点改为该档位已有篇数，一眼看清分布。
    final moodCounts = <int, int>{};
    for (final d in state.diaries) {
      moodCounts[d.moodScore] = (moodCounts[d.moodScore] ?? 0) + 1;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      color: XgTheme.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: state.setSearchQuery,
            textInputAction: TextInputAction.search,
            style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textMain),
            decoration: InputDecoration(
              hintText: '搜索日记正文、标签或情绪词…',
              hintStyle: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
              prefixIcon: Icon(Icons.search, size: 18, color: XgTheme.textSub),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: '清空搜索',
                      icon: const Icon(Icons.close, size: 16),
                      color: XgTheme.textSub,
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                      onPressed: () {
                        _searchCtrl.clear();
                        state.setSearchQuery('');
                      },
                    ),
              filled: true,
              fillColor: XgTheme.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                borderSide: BorderSide(color: XgTheme.divider),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                borderSide: BorderSide(color: XgTheme.divider),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                borderSide: BorderSide(color: XgTheme.primary),
              ),
            ),
          ),
          if (state.hasActiveFilter) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '找到 ${state.filteredDiaries.length} 篇',
                  style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.primary),
                ),
                const Spacer(),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    state.clearFilters();
                  },
                  child: const Text('清空筛选', style: TextStyle(fontSize: XgTheme.fontLabel)),
                ),
              ],
            ),
          ],
          // V3.3.2：搜索框与「整体心情」行之间留出呼吸空间并加小标题，
          // 避免筛选 Chip 紧贴输入框显得拥挤。
          const SizedBox(height: 16),
          Text(
            '整体心情',
            style: TextStyle(
                fontSize: XgTheme.fontBody,
                fontWeight: FontWeight.w600,
                color: XgTheme.textSub),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _Chip(
                  label: '全部',
                  count: state.diaries.length,
                  selected: state.moodFilter == null,
                  onTap: () => state.setMoodFilter(null),
                ),
                for (var score = 1; score <= 5; score++)
                  _Chip(
                    label: XgConstants.moodLabels[score] ?? '',
                    count: moodCounts[score] ?? 0,
                    selected: state.moodFilter == score,
                    onTap: () => state.setMoodFilter(
                      state.moodFilter == score ? null : score,
                    ),
                  ),
              ],
            ),
          ),
          if (state.allTags.isNotEmpty) ...[
            const SizedBox(height: 12),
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

/// 自绘筛选 Chip：规避第三方 ChoiceChip 在部分真机上的选中态同步问题。
class _Chip extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final bool small;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: XgMotion.duration(context, XgMotion.instant),
          curve: XgMotion.standard,
          padding: EdgeInsets.symmetric(
            horizontal: small ? 9 : 11,
            vertical: small ? 5 : 7,
          ),
          decoration: BoxDecoration(
            color: selected ? XgTheme.primary : XgTheme.surface,
            borderRadius: BorderRadius.circular(XgTheme.radiusPill),
            border: Border.all(
              color: selected ? XgTheme.primary : XgTheme.divider,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count != null) ...[
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: small ? 10 : 11,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? XgTheme.onPrimary
                        : (count == 0 ? XgTheme.textSub.withValues(alpha: 0.45) : XgTheme.primary),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: small ? 11 : 12,
                  color: selected ? XgTheme.onPrimary : XgTheme.textSub,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 把命中的检索词高亮显示；未命中或空查询时原样展示。
class _HighlightText extends StatelessWidget {
  final String text;
  final String query;
  final double fontSize;
  final double height;
  final int maxLines;

  const _HighlightText({
    required this.text,
    required this.query,
    required this.fontSize,
    required this.height,
    required this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final q = query.trim();
    if (q.isEmpty) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: fontSize, height: height, color: XgTheme.textMain),
      );
    }
    final lower = text.toLowerCase();
    final target = q.toLowerCase();
    final spans = <TextSpan>[];
    var cursor = 0;
    while (cursor < text.length) {
      final hit = lower.indexOf(target, cursor);
      if (hit < 0) {
        spans.add(TextSpan(text: text.substring(cursor)));
        break;
      }
      if (hit > cursor) spans.add(TextSpan(text: text.substring(cursor, hit)));
      spans.add(
        TextSpan(
          text: text.substring(hit, hit + target.length),
          style: TextStyle(
            color: XgTheme.primary,
            fontWeight: FontWeight.w700,
            backgroundColor: XgTheme.highlightBg,
          ),
        ),
      );
      cursor = hit + target.length;
    }
    return RichText(
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(fontSize: fontSize, height: height, color: XgTheme.textMain),
        children: spans,
      ),
    );
  }
}

/// V3.7：按天分组折叠，默认展开最近一天，其余一天一行；有筛选时全部展开。
class _DayGroup extends StatefulWidget {
  final _DayGroupData data;
  final bool initiallyExpanded;
  final String searchQuery;
  final AppState state;

  const _DayGroup({
    super.key,
    required this.data,
    required this.initiallyExpanded,
    required this.searchQuery,
    required this.state,
  });

  @override
  State<_DayGroup> createState() => _DayGroupState();
}

class _DayGroupState extends State<_DayGroup> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final avg = widget.data.diaries
            .map((d) => d.moodScore)
            .reduce((a, b) => a + b) /
        widget.data.diaries.length;
    final color = XgTheme.moodColor(avg.round());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _dayHeading(widget.data.day),
                    style: TextStyle(
                        fontSize: XgTheme.fontBody,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${widget.data.diaries.length} 篇',
                    style:
                        TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: XgMotion.duration(context, XgMotion.fast),
                    curve: XgMotion.standard,
                    child: Icon(Icons.keyboard_arrow_down,
                        size: 18, color: XgTheme.textSub),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_expanded)
          for (final diary in widget.data.diaries)
            _DiaryTile(
              diary: diary,
              hasAnalysis: widget.state.analysisFor(diary.id) != null,
              searchQuery: widget.searchQuery,
              state: widget.state,
            ),
      ],
    );
  }
}

class _DiaryTile extends StatelessWidget {
  final Diary diary;
  final bool hasAnalysis;
  final String searchQuery;
  final AppState state;

  const _DiaryTile({
    required this.diary,
    required this.hasAnalysis,
    required this.searchQuery,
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
    // V3.3：新卡片入场淡入上浮，已存在的卡片保持不动（由 child 缓存复用）。
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: XgMotion.duration(context, XgMotion.normal),
      curve: XgMotion.standard,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 10),
          child: child,
        ),
      ),
      child: Card(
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
                  style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
                ),
                if (state.personalQuoteFor(diary.id) != null) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: '已存为我的心语',
                    child: Icon(Icons.auto_awesome,
                        size: 12, color: XgTheme.primary),
                  ),
                ],
                const Spacer(),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await Navigator.push<void>(
                        context,
                        XgPageRoute(
                          builder: (_) => EditorPage(diary: diary),
                        ),
                      );
                    } else if (action == 'quote') {
                      await showPersonalQuoteSheet(
                        context,
                        diary.id,
                        content: diary.content,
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
                              child: Text(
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
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'quote',
                      child: Text(state.personalQuoteFor(diary.id) != null
                          ? '编辑我的心语'
                          : '设为我的心语'),
                    ),
                    const PopupMenuItem(value: 'edit', child: Text('编辑')),
                    const PopupMenuItem(value: 'delete', child: Text('删除')),
                  ],
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: Icon(Icons.more_horiz,
                          size: 20, color: XgTheme.textSub),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _HighlightText(
              text: diary.content,
              query: searchQuery,
              fontSize: XgTheme.fontBody,
              height: 1.65,
              maxLines: 6,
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
                          borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                        ),
                        child: Text(
                          EmotionCatalog.labelOf(key),
                          style: TextStyle(
                            fontSize: XgTheme.fontLabel,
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
                          borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                        ),
                        child: Text(
                          '#$t',
                          style: TextStyle(
                            fontSize: XgTheme.fontLabel,
                            color: XgTheme.primary,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 8),
            Divider(height: 1, color: XgTheme.divider),
            Row(
              children: [
                Semantics(
                  label: hasAnalysis ? '查看这篇日记的已有解读' : '读懂这篇日记',
                  button: true,
                  child: TextButton.icon(
                    onPressed: hasAnalysis
                        ? () => showAnalysisDetailDialog(
                              context,
                              state.analysisFor(diary.id)!,
                              onReanalyze: () => showAnalyzeFlow(context, diary),
                            )
                        : () => showAnalyzeFlow(context, diary),
                    icon: Icon(
                      hasAnalysis ? Icons.visibility_outlined : Icons.auto_awesome_outlined,
                      size: 16,
                    ),
                    label: Text(
                      hasAnalysis ? '查看解读' : '读懂这篇',
                      style: const TextStyle(fontSize: XgTheme.fontBody),
                    ),
                  ),
                ),
                if (hasAnalysis)
                  Semantics(
                    label: '重新解读这篇日记',
                    button: true,
                    child: TextButton.icon(
                      onPressed: () => showAnalyzeFlow(context, diary),
                      icon: const Icon(Icons.refresh, size: 15),
                      label: const Text('重新解读',
                          style: TextStyle(fontSize: XgTheme.fontBody)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final bool hasFilter;
  final VoidCallback onStart;

  const _EmptyView({
    required this.hasFilter,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // V7：空态四角星每 4 秒眨一次眼（减少动效时静止）。
          hasFilter
              ? Icon(
                  Icons.filter_alt_off_outlined,
                  size: 52,
                  color: XgTheme.primary.withValues(alpha: 0.5),
                )
              : XgBlinkStar(
                  size: 52,
                  color: XgTheme.primary.withValues(alpha: 0.5),
                ),
          const SizedBox(height: 16),
          Text(
            hasFilter ? '没有符合条件的日记' : '还没写下第一篇',
            style: TextStyle(
                fontSize: XgTheme.fontPageTitle,
                fontWeight: FontWeight.w600,
                color: XgTheme.textMain),
          ),
          const SizedBox(height: 8),
          Text(
            hasFilter
                ? '试试换个关键词，或点「清空筛选」'
                : '今天的心情是什么样子？哪怕只写一句话，也是好好照顾自己的开始。',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
          ),
          if (!hasFilter) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('写下第一篇'),
            ),
          ],
        ],
      ),
    );
  }
}
