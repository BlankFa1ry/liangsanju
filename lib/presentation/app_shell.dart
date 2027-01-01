import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import 'pages/calm_page.dart';
import 'pages/editor_page.dart';
import 'pages/insights_page.dart';
import 'pages/settings_page.dart';
import 'pages/stats_page.dart';
import 'pages/timeline_page.dart';
import 'widgets/xg_button.dart';
import 'widgets/xg_star_icon.dart';

/// 主框架：5 个 Tab + 全页可达「写日记」入口（V3.6 起随滚动方向智能避让）。
/// - 顶部标题与底部导航完全同名（一致性与可识别性）；
/// - 写日记在任意 Tab 都可一步触达，但向下浏览内容时自动缩到右下角边缘，
///   上滑回看或回到顶部时再浮现，避免悬浮按钮遮挡列表与表单；
/// - 切 Tab 时复位为显示，尊重系统「减少动态效果」。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with TickerProviderStateMixin {
  int _index = 0;
  bool _fabVisible = true;
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: XgMotion.normal,
    value: 1,
  );
  late final AnimationController _fabAnim = AnimationController(
    vsync: this,
    duration: XgMotion.normal,
    value: 1,
  );
  late final AnimationController _tabSlide = AnimationController(
    vsync: this,
    duration: XgMotion.fast,
    value: 1,
  );
  late final CurvedAnimation _fabCurve = CurvedAnimation(
    parent: _fabAnim,
    curve: XgMotion.standard,
    reverseCurve: XgMotion.standard,
  );
  late final CurvedAnimation _fabScaleCurve = CurvedAnimation(
    parent: _fabAnim,
    curve: XgMotion.popCurve,
    reverseCurve: XgMotion.standard,
  );
  late final CurvedAnimation _tabSlideCurve = CurvedAnimation(
    parent: _tabSlide,
    curve: XgMotion.standard,
    reverseCurve: XgMotion.standard,
  );
  int _tabDir = 1;

  static const _titles = ['今日', '趋势', '急救', '洞察', '设置'];

  @override
  void dispose() {
    _fabCurve.dispose();
    _fabScaleCurve.dispose();
    _tabSlideCurve.dispose();
    _tabSlide.dispose();
    _fabAnim.dispose();
    _tabFade.dispose();
    super.dispose();
  }

  /// 向下浏览（内容上移，delta > 0）隐藏；向上回看（delta < 0）或回顶显示。
  /// 返回 false，不拦截页面自身的滚动监听。
  bool _onScroll(ScrollNotification n) {
    if (n is ScrollUpdateNotification) {
      final delta = n.scrollDelta ?? 0;
      if (n.metrics.extentBefore <= 8) {
        _setFab(true);
      } else if (delta.abs() > 1.5) {
        _setFab(delta < 0);
      }
    } else if (n is ScrollEndNotification && n.metrics.extentBefore <= 8) {
      _setFab(true);
    }
    return false;
  }

  void _setFab(bool visible) {
    if (_fabVisible == visible) return;
    setState(() => _fabVisible = visible);
    if (visible) {
      _fabAnim.forward();
    } else {
      _fabAnim.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    _tabFade.duration = XgMotion.duration(context, XgMotion.normal);
    _fabAnim.duration = XgMotion.duration(context, XgMotion.normal);
    _tabSlide.duration = XgMotion.duration(context, XgMotion.fast);
    final pages = <Widget>[
      const TimelinePage(),
      const StatsPage(),
      const CalmPage(),
      const InsightsPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: XgMotion.duration(context, XgMotion.fast),
          switchInCurve: XgMotion.standard,
          switchOutCurve: XgMotion.standard,
          child: Text(
            _titles[_index],
            key: ValueKey<int>(_index),
          ),
        ),
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: FadeTransition(
          opacity: _tabFade,
          // C8 shared axis X：相邻 Tab 水平轻移 20px + 淡入，减少动效时不位移。
          child: AnimatedBuilder(
            animation: _tabSlideCurve,
            builder: (context, child) {
              final dx = XgMotion.reduced(context)
                  ? 0.0
                  : (1 - _tabSlideCurve.value) * 20 * _tabDir;
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: IndexedStack(index: _index, children: pages),
          ),
        ),
      ),
      floatingActionButton: IgnorePointer(
        ignoring: !_fabVisible,
        child: AnimatedBuilder(
          animation: Listenable.merge([_fabCurve, _fabScaleCurve]),
          builder: (context, child) {
            final t = _fabCurve.value;
            final s = _fabScaleCurve.value;
            return Transform.translate(
              offset: Offset(56 * (1 - t), 0),
              child: Opacity(
                opacity: t,
                // S5：下滑隐藏 0.90，上滑弹出 0.90→1.03→1.00（easeOutBack 过冲）。
                child: Transform.scale(
                  scale: 0.90 + 0.10 * s,
                  child: child,
                ),
              ),
            );
          },
          child: XgButton(
            key: const ValueKey<String>('xg-fab'),
            label: '写两三句',
            onPressed: () => _openEditor(context),
            height: 56,
            radius: XgTheme.radiusPill,
            leading: Icon(
              Icons.star_rounded,
              size: 18,
              color: XgTheme.accentGoldSoft,
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i == _index) return;
          _tabDir = i > _index ? 1 : -1;
          setState(() => _index = i);
          _setFab(true);
          // 切 Tab 时整页沿水平方向轻移 + 淡入，保留 IndexedStack 的各页状态。
          _tabFade.forward(from: 0.35);
          _tabSlide.forward(from: 0);
        },
        backgroundColor: XgTheme.surface,
        indicatorColor: XgTheme.primarySoft,
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: _TabBounce(
              key: ValueKey<int>(_index == 0 ? 1 : 0),
              child: Icon(Icons.today),
            ),
            label: '今日',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: _TabBounce(
              key: ValueKey<int>(_index == 1 ? 1 : 0),
              child: Icon(Icons.show_chart),
            ),
            label: '趋势',
          ),
          NavigationDestination(
            icon: Icon(Icons.spa_outlined),
            selectedIcon: _TabBounce(
              key: ValueKey<int>(_index == 2 ? 1 : 0),
              child: Icon(Icons.spa),
            ),
            label: '急救',
          ),
          NavigationDestination(
            icon: XgStarIcon(size: 24, color: XgTheme.textSub),
            selectedIcon: _TabBounce(
              key: ValueKey<int>(_index == 3 ? 1 : 0),
              child: XgStarIcon(size: 24, color: XgTheme.primary, filled: true),
            ),
            label: '洞察',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: _TabBounce(
              key: ValueKey<int>(_index == 4 ? 1 : 0),
              child: Icon(Icons.settings),
            ),
            label: '设置',
          ),
        ],
      ),
    );
  }

  Future<void> _openEditor(BuildContext context) async {
    await Navigator.push<void>(
      context,
      XgPageRoute(builder: (_) => const EditorPage()),
    );
  }
}

/// Tab 选中图标弹一下：1.0 → 1.12 → 1.0（easeOutBack，180ms）；减少动效时不动。
class _TabBounce extends StatelessWidget {
  final Widget child;

  const _TabBounce({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (XgMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.78, end: 1.0),
      duration: XgMotion.popMicro,
      curve: XgMotion.popCurve,
      builder: (context, v, child) =>
          Transform.scale(scale: v, child: child),
      child: child,
    );
  }
}
