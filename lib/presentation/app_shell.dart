import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import 'pages/calm_page.dart';
import 'pages/editor_page.dart';
import 'pages/insights_page.dart';
import 'pages/settings_page.dart';
import 'pages/stats_page.dart';
import 'pages/timeline_page.dart';

/// 主框架：4 个 Tab + 统一新建日记入口。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: XgMotion.normal,
    value: 1,
  );

  static const _titles = ['心光', '情绪趋势', '情绪急救', '洞察', '设置'];

  @override
  void dispose() {
    _tabFade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _tabFade.duration = XgMotion.duration(context, XgMotion.normal);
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
      body: FadeTransition(
        opacity: _tabFade,
        child: IndexedStack(index: _index, children: pages),
      ),
      floatingActionButton: _index <= 1
          ? FloatingActionButton.extended(
              onPressed: () => _openEditor(context),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('写日记'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i == _index) return;
          setState(() => _index = i);
          // 切 Tab 时整页轻微淡入，保留 IndexedStack 的各页状态。
          _tabFade.forward(from: 0.35);
        },
        backgroundColor: XgTheme.surface,
        indicatorColor: XgTheme.primarySoft,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.timeline_outlined),
            selectedIcon: Icon(Icons.timeline),
            label: '时间轴',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: Icon(Icons.show_chart),
            label: '统计',
          ),
          NavigationDestination(
            icon: Icon(Icons.spa_outlined),
            selectedIcon: Icon(Icons.spa),
            label: '急救',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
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
