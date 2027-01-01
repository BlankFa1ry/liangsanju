import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import 'pages/calm_page.dart';
import 'pages/editor_page.dart';
import 'pages/insights_page.dart';
import 'pages/settings_page.dart';
import 'pages/stats_page.dart';
import 'pages/timeline_page.dart';
import 'widgets/xg_page.dart';
import 'widgets/xg_star_icon.dart';

/// 主框架（V1.0.1）：
/// - 去掉 Material AppBar、原生 NavigationBar 与全局悬浮 FAB；
/// - 渐变底 + 各页自绘大标题；底部为屏内悬浮玻璃胶囊导航（四周留边）；
/// - 写入口做成胶囊右侧同排的圆形主按钮，始终在屏幕内，不与内容重叠遮挡；
/// - 切 Tab 时整页水平轻移 + 淡入，尊重系统「减少动态效果」。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with TickerProviderStateMixin {
  int _index = 0;
  int _tabDir = 1;

  /// 首次进入某个 Tab 时才真正构建页面：既减少启动负担，也让该页的卡片
  /// 错峰上浮入场真实可见；已访问过的页面保留状态与滚动位置。
  final List<bool> _visited = <bool>[true, false, false, false, false];

  /// 每次切到某个 Tab 时递增该页 epoch，让页面里已缓存的 XgEntrance 重播入场。
  final List<int> _entranceEpoch = <int>[0, 0, 0, 0, 0];
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: XgMotion.normal,
    value: 1,
  );
  late final AnimationController _tabSlide = AnimationController(
    vsync: this,
    duration: XgMotion.fast,
    value: 1,
  );
  late final CurvedAnimation _tabSlideCurve = CurvedAnimation(
    parent: _tabSlide,
    curve: XgMotion.standard,
    reverseCurve: XgMotion.standard,
  );

  /// 底栏玻璃滑块的果冻位置：用弹簧物理代替固定曲线，滑动中轻微横向拉伸、
  /// 纵向压扁，越过目标后自然回弹，像一颗会呼吸的果冻。
  late final AnimationController _pill = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  static const _items = <({String label, IconData icon, IconData active})>[
    (label: '今日', icon: Icons.today_outlined, active: Icons.today_rounded),
    (label: '趋势', icon: Icons.show_chart_rounded, active: Icons.show_chart_rounded),
    (label: '急救', icon: Icons.spa_outlined, active: Icons.spa_rounded),
    (label: '洞察', icon: Icons.star_border_rounded, active: Icons.star_rounded),
    (label: '设置', icon: Icons.settings_outlined, active: Icons.settings_rounded),
  ];

  @override
  void dispose() {
    _pill.dispose();
    _tabSlideCurve.dispose();
    _tabSlide.dispose();
    _tabFade.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) return;
    _tabDir = i > _index ? 1 : -1;
    final reduced = XgMotion.reduced(context);
    setState(() {
      _index = i;
      _visited[i] = true;
      _entranceEpoch[i]++;
    });
    if (reduced) {
      _pill.value = i.toDouble();
    } else {
      _pill.animateWith(
        SpringSimulation(
          XgSpring.bouncy,
          _pill.value,
          i.toDouble(),
          0,
        ),
      );
    }
    _tabFade.forward(from: 0.35);
    _tabSlide.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    _tabFade.duration = XgMotion.duration(context, XgMotion.normal);
    _tabSlide.duration = XgMotion.duration(context, XgMotion.fast);
    final pages = <Widget>[
      const TimelinePage(),
      const StatsPage(),
      const CalmPage(),
      const InsightsPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      backgroundColor: XgTheme.background,
      body: XgBackdrop(
        child: Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: _tabFade,
                child: AnimatedBuilder(
                  animation: _tabSlideCurve,
                  builder: (context, child) {
                    final dx = XgMotion.reduced(context)
                        ? 0.0
                        : (1 - _tabSlideCurve.value) * 18 * _tabDir;
                    return Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    );
                  },
                  child: IndexedStack(
                    index: _index,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        TickerMode(
                          enabled: _index == i,
                          child: XgEntranceScope(
                            epoch: _entranceEpoch[i],
                            active: _index == i,
                            child: _visited[i]
                                ? pages[i]
                                : const SizedBox.expand(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: XgGlassPanel(
                          padding: const EdgeInsets.all(4),
                          child: SizedBox(
                            height: 56,
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final itemW = constraints.maxWidth / _items.length;
                                return Stack(
                                  children: [
                                    AnimatedBuilder(
                                      animation: _pill,
                                      builder: (context, _) {
                                        final pos = _pill.value;
                                        // 离目标越远越被拉长、压扁；到站后恢复 1:1。
                                        final stretch = (pos - _index)
                                            .abs()
                                            .clamp(0.0, 1.0);
                                        final reduced =
                                            XgMotion.reduced(context);
                                        final sx = reduced
                                            ? 1.0
                                            : 1.0 + 0.16 * stretch;
                                        final sy = reduced
                                            ? 1.0
                                            : 1.0 - 0.07 * stretch;
                                        return Positioned(
                                          left: pos * itemW + 2,
                                          top: 0,
                                          bottom: 0,
                                          width: itemW - 4,
                                          child: IgnorePointer(
                                            child: Transform.scale(
                                              scaleX: sx,
                                              scaleY: sy,
                                              alignment: Alignment.center,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: XgTheme.primarySoft
                                                      .withValues(alpha: 0.90),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          XgTheme.radiusPill),
                                                  border: Border.all(
                                                    color: XgTheme.cardStroke,
                                                    width: 1,
                                                  ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: XgTheme.primary
                                                          .withValues(
                                                              alpha: 0.12),
                                                      blurRadius: 12,
                                                      offset:
                                                          const Offset(0, 3),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    Row(
                                      children: [
                                        for (var i = 0; i < _items.length; i++)
                                          Expanded(
                                            child: _NavItem(
                                              key: ValueKey<String>('xg-tab-$i'),
                                              item: _items[i],
                                              selected: _index == i,
                                              onTap: () => _select(i),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _WriteButton(onTap: () => _openEditor(context)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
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

class _NavItem extends StatelessWidget {
  final ({String label, IconData icon, IconData active}) item;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? XgTheme.primary : XgTheme.textSub;
    final Widget icon = item.label == '洞察'
        ? XgStarIcon(size: 22, color: color, filled: selected)
        : Icon(selected ? item.active : item.icon, size: 22, color: color);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.06 : 1.0,
                duration: XgMotion.duration(context, XgMotion.fast),
                curve: XgMotion.pressCurve,
                child: icon,
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: XgTheme.fontCaption,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 写入口：圆形青绿渐变按钮，按下轻弹回位，与玻璃胶囊同排、始终在安全区内。
/// V1.1.1：加回弹簧回弹与松手淡光晕，和定版「06 按钮按压回弹」一致。
class _WriteButton extends StatefulWidget {
  final VoidCallback onTap;

  const _WriteButton({required this.onTap});

  @override
  State<_WriteButton> createState() => _WriteButtonState();
}

class _WriteButtonState extends State<_WriteButton>
    with TickerProviderStateMixin {
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: XgMotion.press,
  );
  late final AnimationController _halo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void dispose() {
    _halo.dispose();
    _press.dispose();
    super.dispose();
  }

  void _down() {
    if (XgMotion.reduced(context)) return;
    _press.animateTo(1, duration: XgMotion.press, curve: XgMotion.standard);
  }

  void _release() {
    if (XgMotion.reduced(context)) return;
    _press.animateWith(
      XgSpring.settle(spring: XgSpring.snap, from: _press.value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = XgMotion.reduced(context);
    return Semantics(
      button: true,
      label: '写两三句',
      child: GestureDetector(
        key: const ValueKey<String>('xg-write-btn'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _down(),
        onTapCancel: _release,
        onTapUp: (_) {
          _release();
          if (!reduced) _halo.forward(from: 0);
          widget.onTap();
        },
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (!reduced)
              AnimatedBuilder(
                animation: _halo,
                builder: (context, _) {
                  final p = _halo.value;
                  if (p <= 0 || p >= 1) return const SizedBox.shrink();
                  final e = Curves.easeOutCubic.transform(p);
                  final s = 60 + 22 * e;
                  return IgnorePointer(
                    child: Container(
                      width: s,
                      height: s,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: XgTheme.primary
                              .withValues(alpha: (1 - e) * 0.28),
                          width: 1.6,
                        ),
                      ),
                    ),
                  );
                },
              ),
            AnimatedBuilder(
              animation: _press,
              builder: (context, child) => Transform.scale(
                scale: 1 - 0.08 * _press.value,
                child: child,
              ),
              child: Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: XgTheme.primaryGradient,
                  ),
                  border: Border.all(color: XgTheme.heroBorder, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: XgTheme.primary.withValues(alpha: 0.30),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.edit_rounded,
                  size: 24,
                  color: XgTheme.onPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
