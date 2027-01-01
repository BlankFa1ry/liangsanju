import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import 'xg_page.dart';

/// 心情月历（V3.5）：用颜色 + 文字双编码回看一个月起伏，
/// 与「近 7/30 天」共用同一份本地日记口径，不新增权限、不联网。
class MoodCalendar extends StatefulWidget {
  final List<Diary> diaries;
  final DateTime? initialMonth;

  const MoodCalendar({
    super.key,
    required this.diaries,
    this.initialMonth,
  });

  @override
  State<MoodCalendar> createState() => _MoodCalendarState();
}

class _MoodCalendarState extends State<MoodCalendar> {
  late DateTime _month;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = widget.initialMonth ?? DateTime(now.year, now.month, 1);
  }

  Map<DateTime, List<Diary>> _byDay() {
    final map = <DateTime, List<Diary>>{};
    for (final d in widget.diaries) {
      final day = DateTime(d.createdTime.year, d.createdTime.month, d.createdTime.day);
      map.putIfAbsent(day, () => []).add(d);
    }
    return map;
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
      _selectedDay = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final byDay = _byDay();
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // 周一为第一列（Dart weekday: 1=周一）。
    final leadingBlanks = _month.weekday - 1;
    final selected = _selectedDay;
    final selectedDiaries = selected == null ? const <Diary>[] : (byDay[selected] ?? const <Diary>[]);

    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '心情月历',
                style: TextStyle(
                    fontSize: XgTheme.fontSectionTitle,
                    fontWeight: FontWeight.w700,
                    color: XgTheme.textMain),
              ),
              const Spacer(),
              IconButton(
                tooltip: '上个月',
                icon: Icon(Icons.chevron_left, size: 20, color: XgTheme.textSub),
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(-1),
              ),
              Text(
                '${_month.year}年${_month.month}月',
                style: TextStyle(
                    fontSize: XgTheme.fontBody,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain),
              ),
              IconButton(
                tooltip: '下个月',
                icon:
                    Icon(Icons.chevron_right, size: 20, color: XgTheme.textSub),
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '有记录＝心情色底 + 同色圆点（当天多篇取平均）；浅白空格＝未记录；点一天可回看当天写了什么',
            style: TextStyle(
                fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _LegendChip(
                label: '有记录',
                fill: XgTheme.moodColor(4).withValues(alpha: 0.38),
                dot: XgTheme.moodColor(4),
              ),
              const SizedBox(width: 8),
              _LegendChip(
                label: '未记录',
                fill: XgTheme.unrecordedBg,
                dot: null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final w in ['一', '二', '三', '四', '五', '六', '日'])
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style:
                          TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (context, index) {
              if (index < leadingBlanks) return const SizedBox.shrink();
              final dayNum = index - leadingBlanks + 1;
              final day = DateTime(_month.year, _month.month, dayNum);
              final list = byDay[day] ?? const <Diary>[];
              final isSelected = selected == day;
              final avg = list.isEmpty
                  ? 0.0
                  : list.map((d) => d.moodScore).reduce((a, b) => a + b) /
                      list.length;
              final color = list.isEmpty ? null : XgTheme.moodColor(avg.round());
              return Semantics(
                label: '${_month.month}月$dayNum日，'
                    '${list.isEmpty ? '未记录' : '${XgConstants.moodLabels[avg.round()]}，${list.length}篇'}',
                button: true,
                selected: isSelected,
                child: InkWell(
                  borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                  onTap: () => setState(() {
                    _selectedDay = isSelected ? null : day;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: color == null
                          ? XgTheme.unrecordedBg
                          : color.withValues(alpha: 0.38),
                      borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                      border: Border.all(
                        color: isSelected
                            ? XgTheme.primary
                            : (color == null
                                ? XgTheme.cardStroke
                                : color.withValues(alpha: 0.85)),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$dayNum',
                          style: TextStyle(
                            fontSize: XgTheme.fontBody,
                            fontWeight: color != null || isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: color != null || isSelected
                                ? XgTheme.textMain
                                : XgTheme.textSub,
                          ),
                        ),
                        if (color != null) ...[
                          const SizedBox(height: 2),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                                color: color, shape: BoxShape.circle),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          if (selected != null) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: XgTheme.divider),
            const SizedBox(height: 10),
            Text(
              '${selected.month}月${selected.day}日',
              style: TextStyle(
                  fontSize: XgTheme.fontBody,
                  fontWeight: FontWeight.w600,
                  color: XgTheme.textMain),
            ),
            const SizedBox(height: 6),
            if (selectedDiaries.isEmpty)
              Text(
                '这天没有留下记录，歇着也很好。',
                style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
              )
            else
              for (final d in selectedDiaries.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(top: 6),
                        decoration: BoxDecoration(
                          color: XgTheme.moodColor(d.moodScore),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          d.content.replaceAll(RegExp(r'\s+'), ' '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: XgTheme.fontBody,
                              height: 1.5,
                              color: XgTheme.textMain),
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

/// 月历图例：明确区分「有记录」与「未记录」，不只靠颜色深浅猜。
class _LegendChip extends StatelessWidget {
  final String label;
  final Color fill;
  final Color? dot;

  const _LegendChip({required this.label, required this.fill, this.dot});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            border: Border.all(
              color: dot?.withValues(alpha: 0.85) ?? XgTheme.cardStroke,
              width: 1,
            ),
          ),
          child: dot == null
              ? null
              : Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
        ),
      ],
    );
  }
}
