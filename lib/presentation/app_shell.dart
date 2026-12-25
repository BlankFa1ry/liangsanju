import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import 'pages/calm_page.dart';
import 'pages/editor_page.dart';
import 'pages/insights_page.dart';
import 'pages/settings_page.dart';
import 'pages/stats_page.dart';
import 'pages/timeline_page.dart';

/// 主框架：5 个 Tab + 全页常驻「写日记」入口。
/// V3.5 HCI 整改：顶部标题与底部导航完全同名（一致性与可识别性），
/// 写日记作为核心动作在任意 Tab 都可一步触达（Fitts 定律）。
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

  static const _titles = ['心光', '趋势', '急救', '洞察', '设置'];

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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('写日记'),
      ),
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
