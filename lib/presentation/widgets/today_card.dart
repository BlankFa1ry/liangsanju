import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/xg_vectors.dart';
import '../../domain/entities.dart';
import '../pages/editor_page.dart';
import '../pages/share_card_page.dart';
import '../providers.dart';
import 'quick_note_sheet.dart';
import 'xg_button.dart';
import 'xg_star_icon.dart';

/// 首页「今日卡」（V1.0 M2 · 视觉层）：
/// - 状态 A 今天还没记：描边星（极慢呼吸）+ 一句问候 + 唯一主按钮「写两三句」→ 3 秒快记；
/// - 状态 B 今天已记：实心金星 + 今日情绪词 + 「已连续 N 天」+ 次按钮「看看这篇」/ Ghost「再记一条」；
/// - 状态 C 断档后回来再记：文案「回来就好，今天重新开始」，不红叉、不罚断签。
/// 所有数据都来自现有 AppState（diaries / streakDays），不新增任何表或引擎逻辑。
class TodayCard extends StatefulWidget {
  const TodayCard({super.key});

  @override
  State<TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends State<TodayCard> {
  final GlobalKey _cardKey = GlobalKey();
  ScrollPosition? _pos;
  double _collapse = 0;
  double _glowX = 0;
  double _glow = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pos = Scrollable.maybeOf(context)?.position;
    if (pos != _pos) {
      _pos?.removeListener(_onScroll);
      _pos = pos;
      _pos?.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _pos?.removeListener(_onScroll);
    super.dispose();
  }

  /// S4：首页上滑时今日卡按滚动比例轻缩（1→0.96）、圆角 24→28；回顶还原。
  void _onScroll() {
    final p = (_pos?.pixels ?? 0).clamp(0.0, 120.0) / 120.0;
    if ((p - _collapse).abs() > 0.02) {
      setState(() => _collapse = p);
    }
  }

  void _setGlow(double x, double v) {
    if (!mounted) return;
    setState(() {
      _glowX = x;
      _glow = v;
    });
  }

  DateTime get _now => DateTime.now();

  List<Diary> _todayDiaries(List<Diary> all) {
    final now = _now;
    return all
        .where((d) =>
            d.createdTime.year == now.year &&
            d.createdTime.month == now.month &&
            d.createdTime.day == now.day)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  int _monthDays(List<Diary> all) {
    final now = _now;
    final days = <int>{};
    for (final d in all) {
      if (d.createdTime.year == now.year && d.createdTime.month == now.month) {
        days.add(d.createdTime.day);
      }
    }
    return days.length;
  }

  Rect? _cardRect() {
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _openQuickNote() async {
    final state = context.read<AppState>();
    final rect = _cardRect();
    final saved = await Navigator.of(context).push<Diary>(
      XgMorphRoute<Diary>(
        builder: (_) => const QuickNoteSheet(),
        fromRect: rect,
        fromRadius: XgTheme.radiusCard,
      ),
    );
    if (saved == null || !mounted) return;
    await showXgCelebration(context);
    if (!mounted) return;
    await maybeShowMilestone(context, state, saved: saved);
  }

  void _openTodayDiary(Diary diary) {
    Navigator.of(context).push<void>(
      XgPageRoute(builder: (_) => EditorPage(diary: diary)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final today = _todayDiaries(state.diaries);
    final hasToday = today.isNotEmpty;
    final streak = state.streakDays;
    final monthDays = _monthDays(state.diaries);
    final returning = hasToday && streak == 0;
    final stateKey = hasToday ? (returning ? 'C' : 'B') : 'A';
    final now = _now;
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final dateLabel =
        '${now.month}月${now.day}日 · 周${weekdays[now.weekday - 1]}';
    final reduced = XgMotion.reduced(context);

    final subParts = <String>[
      if (streak > 0) '已连续 $streak 天',
      if (monthDays > 0) '这个月来了 $monthDays 天',
    ];

    final p = reduced ? 0.0 : _collapse;
    final radius = XgTheme.radiusCard + 4 * p;
    final card = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: XgTheme.cardShadow,
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              key: _cardKey,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: XgTheme.heroGradient,
                  stops: const [0.0, 0.52, 1.0],
                ),
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: XgTheme.heroBorder, width: 1),
              ),
              child: Stack(
        children: [
          Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                dateLabel,
                style: TextStyle(
                  fontSize: XgTheme.fontLabel,
                  color: XgTheme.textSub,
                ),
              ),
              const Spacer(),
              AnimatedSwitcher(
                duration: XgMotion.duration(context, XgMotion.normal),
                switchInCurve: XgMotion.standard,
                child: hasToday
                    ? Container(
                        key: const ValueKey<String>('star-on'),
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: XgTheme.accentGoldSoft,
                          shape: BoxShape.circle,
                        ),
                        child: XgStarIcon(
                          size: 28,
                          color: XgTheme.accentGold,
                          filled: true,
                        ),
                      )
                    : _BreathingStar(
                        key: const ValueKey<String>('star-off'),
                        animate: !reduced,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          AnimatedSwitcher(
            duration: XgMotion.duration(context, XgMotion.fast),
            switchInCurve: XgMotion.standard,
            switchOutCurve: XgMotion.standard,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topLeft,
              children: [...previous, ?current],
            ),
            child: Column(
              key: ValueKey<String>(stateKey),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!hasToday)
                  Text(
                    '今天，想对自己说点什么？',
                    style: TextStyle(
                      fontSize: XgTheme.fontSectionTitle,
                      fontWeight: FontWeight.w700,
                      color: XgTheme.textMain,
                      height: 1.4,
                    ),
                  )
                else if (returning)
                  Text(
                    '回来就好，今天重新开始',
                    style: TextStyle(
                      fontSize: XgTheme.fontSectionTitle,
                      fontWeight: FontWeight.w700,
                      color: XgTheme.textMain,
                      height: 1.4,
                    ),
                  )
                else
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: XgTheme.moodColor(today.first.moodScore)
                              .withValues(alpha: 0.20),
                          borderRadius:
                              BorderRadius.circular(XgTheme.radiusPill),
                        ),
                        child: Text(
                          '今天 · ${XgConstants.moodLabels[today.first.moodScore] ?? '记下了'}',
                          style: TextStyle(
                            fontSize: XgTheme.fontBodySm,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.textMain,
                          ),
                        ),
                      ),
                      if (today.length > 1) ...[
                        const SizedBox(width: 8),
                        Text(
                          '记了 ${today.length} 条',
                          style: TextStyle(
                            fontSize: XgTheme.fontLabel,
                            color: XgTheme.textSub,
                          ),
                        ),
                      ],
                    ],
                  ),
                if (subParts.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    subParts.join(' · '),
                    style: TextStyle(
                      fontSize: XgTheme.fontLabel,
                      fontWeight: streak > 0 ? FontWeight.w600 : FontWeight.w400,
                      color: streak > 0
                          ? XgTheme.accentGoldText
                          : XgTheme.textSub,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          _QuoteLine(state: state),
          const SizedBox(height: 12),
          if (!hasToday)
            XgButton(
              key: const ValueKey<String>('today-write-btn'),
              label: '写两三句',
              expand: true,
              height: 52,
              onPressed: _openQuickNote,
            )
          else
            Row(
              children: [
                Expanded(
                  child: XgButton(
                    key: const ValueKey<String>('today-view-btn'),
                    label: '看看这篇',
                    variant: XgButtonVariant.tonal,
                    expand: true,
                    onPressed: () => _openTodayDiary(today.first),
                  ),
                ),
                const SizedBox(width: 8),
                XgButton(
                  key: const ValueKey<String>('today-again-btn'),
                  label: '再记一条',
                  variant: XgButtonVariant.ghost,
                  onPressed: _openQuickNote,
                ),
              ],
            ),
          ],
        ),
          // G2 跟手光：按住卡片左右滑动时一道柔光带跟着手指走，松手淡出。
          if (_glow > 0 && !reduced)
            Positioned(
              left: _glowX - 30,
              top: 0,
              bottom: 0,
              width: 60,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        XgTheme.primary.withValues(alpha: 0),
                        XgTheme.primary.withValues(alpha: 0.18 * _glow),
                        XgTheme.primary.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
              ),
            ),
          ),
        ),
      ),
    );
    if (reduced || p == 0) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (d) => _setGlow(d.localPosition.dx, 1),
        onHorizontalDragUpdate: (d) => _setGlow(d.localPosition.dx, 1),
        onHorizontalDragEnd: (_) => _setGlow(_glowX, 0),
        onHorizontalDragCancel: () => _setGlow(_glowX, 0),
        child: card,
      );
    }
    return Transform.scale(
      scale: 1 - 0.04 * p,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (d) => _setGlow(d.localPosition.dx, 1),
        onHorizontalDragUpdate: (d) => _setGlow(d.localPosition.dx, 1),
        onHorizontalDragEnd: (_) => _setGlow(_glowX, 0),
        onHorizontalDragCancel: () => _setGlow(_glowX, 0),
        child: card,
      ),
    );
  }
}

/// 未记状态的描边星：极慢呼吸（6 秒一轮，opacity 0.85↔1.0、scale 1.0↔1.03），
/// 不熄灭、不灰；减少动效时保持静止。
class _BreathingStar extends StatefulWidget {
  final bool animate;

  const _BreathingStar({super.key, required this.animate});

  @override
  State<_BreathingStar> createState() => _BreathingStarState();
}

class _BreathingStarState extends State<_BreathingStar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: XgMotion.idleBreath,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: XgMotion.breath,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final star = XgStarIcon(
      size: 28,
      color: XgTheme.primary.withValues(alpha: 0.85),
    );
    if (!widget.animate) return SizedBox(width: 44, height: 44, child: Center(child: star));
    return SizedBox(
      width: 44,
      height: 44,
      child: Center(
        child: AnimatedBuilder(
          animation: _curve,
          builder: (context, child) => Opacity(
            opacity: 0.85 + 0.15 * _curve.value,
            child: Transform.scale(
              scale: 1.0 + 0.03 * _curve.value,
              child: child,
            ),
          ),
          child: star,
        ),
      ),
    );
  }
}

/// 今日心语并入今日卡：一行轻量文案 + 收藏 / 换一句 / 分享三个小图标。
class _QuoteLine extends StatelessWidget {
  final AppState state;

  const _QuoteLine({required this.state});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, thickness: 1, color: XgTheme.divider),
          const SizedBox(height: 6),
          Row(
            children: [
              XgStarIcon(
                size: 14,
                color: XgTheme.primary.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: AnimatedSwitcher(
                  duration: XgMotion.duration(context, XgMotion.normal),
                  switchInCurve: XgMotion.standard,
                  switchOutCurve: XgMotion.standard,
                  child: Text(
                    state.todayQuote,
                    key: ValueKey<String>(state.todayQuote),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: XgTheme.fontBodySm,
                      height: 1.5,
                      color: XgTheme.textSub,
                    ),
                  ),
                ),
              ),
              _MiniIcon(
                icon: state.isTodayQuoteFavorite
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                tooltip: state.isTodayQuoteFavorite ? '取消收藏' : '收藏这句',
                onTap: () => state.toggleFavoriteQuote(),
              ),
              _MiniIcon(
                icon: Icons.refresh_rounded,
                tooltip: '换一句',
                onTap: () => state.nextQuote(),
              ),
              _MiniIcon(
                icon: Icons.ios_share_rounded,
                tooltip: '做成分享卡',
                onTap: () => Navigator.push<void>(
                  context,
                  XgPageRoute(
                    builder: (_) => ShareCardPage(
                      quote: state.todayQuote,
                      personal: state.isTodayQuotePersonal,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MiniIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 18, color: XgTheme.primary),
          ),
        ),
      ),
    );
  }
}