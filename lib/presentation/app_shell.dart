import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import 'pages/calm_page.dart';
import 'pages/editor_page.dart';
import 'pages/insights_page.dart';
import 'pages/settings_page.dart';
import 'pages/stats_page.dart';
import 'pages/timeline_page.dart';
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
  late final CurvedAnimation _fabCurve = CurvedAnimation(
    parent: _fabAnim,
    curve: XgMotion.standard,
    reverseCurve: XgMotion.standard,
  );

  static const _titles = ['心光', '趋势', '急救', '洞察', '设置'];

  @override
  void dispose() {
    _fabCurve.dispose();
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
          child: IndexedStack(index: _index, children: pages),
        ),
      ),
      floatingActionButton: IgnorePointer(
        ignoring: !_fabVisible,
        child: AnimatedBuilder(
          animation: _fabCurve,
          builder: (context, child) {
            final t = _fabCurve.value;
            return Transform.translate(
              offset: Offset(56 * (1 - t), 0),
              child: Opacity(
                opacity: t,
                child: Transform.scale(
                  scale: 0.78 + 0.22 * t,
                  child: child,
                ),
              ),
            );
          },
          child: FloatingActionButton.extended(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('写日记'),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i == _index) return;
          setState(() => _index = i);
          _setFab(true);
          // 切 Tab 时整页轻微淡入，保留 IndexedStack 的各页状态。
          _tabFade.forward(from: 0.35);
        },
        backgroundColor: XgTheme.surface,
        indicatorColor: XgTheme.primarySoft,
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.timeline_outlined),
            selectedIcon: Icon(Icons.timeline),
            label: '心光',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: Icon(Icons.show_chart),
            label: '趋势',
          ),
          NavigationDestination(
            icon: Icon(Icons.spa_outlined),
            selectedIcon: Icon(Icons.spa),
            label: '急救',
          ),
          NavigationDestination(
            icon: XgStarIcon(size: 24, color: XgTheme.textSub),
            selectedIcon: XgStarIcon(size: 24, color: XgTheme.primary, filled: true),
            label: '洞察',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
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
