import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xinguang_app/core/motion.dart';
import 'package:xinguang_app/main.dart';
import 'package:xinguang_app/presentation/pages/calm_page.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/pages/insights_page.dart';
import 'package:xinguang_app/presentation/pages/privacy_page.dart';
import 'package:xinguang_app/presentation/pages/settings_page.dart';
import 'package:xinguang_app/presentation/pages/stats_page.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/today_card.dart';

/// 整应用冒烟测试（V1.0.1 壳层）：真实 XingGuangApp 挂载，验证屏内玻璃胶囊导航、
/// 写入口常驻、五个 Tab 切换与今日页瘦身结构。
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> mountApp(WidgetTester tester, {bool showPrivacy = false}) async {
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: XingGuangApp(showPrivacy: showPrivacy),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('完整应用可构建并显示底部 5 个 Tab 与首个页面', (tester) async {
    await mountApp(tester);

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsNothing);
    for (final label in ['今日', '趋势', '急救', '洞察', '设置']) {
      expect(find.text(label), findsWidgets, reason: '缺少底部 Tab：$label');
    }
    for (var i = 0; i < 5; i++) {
      expect(find.byKey(ValueKey<String>('xg-tab-$i')), findsOneWidget);
    }
    // 屏内玻璃胶囊写入口常驻且完全在屏幕内。
    final write = find.byKey(const ValueKey<String>('xg-write-btn'));
    expect(write, findsOneWidget);
    final rect = tester.getRect(write);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(screen.width));
    expect(rect.bottom, lessThanOrEqualTo(screen.height));
    expect(find.byType(TimelinePage), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });

  testWidgets('zh_CN 本地化委托已注册，Material 组件可正常解析', (tester) async {
    await mountApp(tester);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.locale, const Locale('zh', 'CN'));
    expect(app.localizationsDelegates, isNotNull);
    expect(app.localizationsDelegates, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('5 个 Tab 逐个切换均能正常渲染', (tester) async {
    await mountApp(tester);

    final expectedPages = <int, Type>{
      1: StatsPage,
      2: CalmPage,
      3: InsightsPage,
      4: SettingsPage,
      0: TimelinePage,
    };
    final labels = ['今日', '趋势', '急救', '洞察', '设置'];
    for (final entry in expectedPages.entries) {
      await tester.tap(find.byKey(ValueKey<String>('xg-tab-${entry.key}')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull,
          reason: '切到「${labels[entry.key]}」时抛异常');
      expect(find.byType(entry.value), findsOneWidget,
          reason: '「${labels[entry.key]}」对应页面未渲染');
      expect(find.byKey(const ValueKey<String>('xg-write-btn')), findsOneWidget,
          reason: '「${labels[entry.key]}」缺少写日记入口');
      expect(find.text(labels[entry.key]), findsWidgets);
      expect(find.byType(ErrorWidget), findsNothing);
    }
  });

  testWidgets('每次切回 Tab，列表卡片的错峰入场都会重播', (tester) async {
    final state = AppState()..loading = false;
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const XingGuangApp(showPrivacy: false),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    double timelineEntryOpacity() {
      final entrance = find
          .descendant(
            of: find.byType(TimelinePage),
            matching: find.byType(XgEntrance),
          )
          .first;
      final opacity = find
          .descendant(of: entrance, matching: find.byType(Opacity))
          .first;
      return tester.widget<Opacity>(opacity).opacity;
    }

    expect(timelineEntryOpacity(), closeTo(1.0, 0.001));
    double settingsEntryOpacity() {
      final entrance = find
          .descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(XgEntrance),
          )
          .first;
      final opacity = find
          .descendant(of: entrance, matching: find.byType(Opacity))
          .first;
      return tester.widget<Opacity>(opacity).opacity;
    }

    // 去「设置」再切回「今日」：缓存的今日页入场应重新播放。
    await tester.tap(find.byKey(const ValueKey<String>('xg-tab-4')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byKey(const ValueKey<String>('xg-tab-0')));
    await tester.pump();
    expect(timelineEntryOpacity(), lessThan(1.0));
    await tester.pump(const Duration(milliseconds: 100));
    final mid = timelineEntryOpacity();
    expect(mid, greaterThan(0.0));
    expect(mid, lessThan(1.0));
    await tester.pump(const Duration(seconds: 2));
    expect(timelineEntryOpacity(), closeTo(1.0, 0.001));

    // 再切到「今日」、切回「设置」：设置页列表也逐次重播。
    await tester.tap(find.byKey(const ValueKey<String>('xg-tab-0')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byKey(const ValueKey<String>('xg-tab-4')));
    await tester.pump();
    expect(settingsEntryOpacity(), lessThan(1.0));
    await tester.pump(const Duration(seconds: 2));
    expect(settingsEntryOpacity(), closeTo(1.0, 0.001));

    // 第二次切回「今日」同样重播，不是只播一次。
    await tester.tap(find.byKey(const ValueKey<String>('xg-tab-4')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byKey(const ValueKey<String>('xg-tab-0')));
    await tester.pump();
    expect(timelineEntryOpacity(), lessThan(1.0));
    await tester.pump(const Duration(seconds: 2));
    expect(timelineEntryOpacity(), closeTo(1.0, 0.001));
  });

  testWidgets('从主屏可进入写日记页并返回（XgPageRoute 转场）', (tester) async {
    await mountApp(tester);

    await tester.tap(find.byKey(const ValueKey<String>('xg-write-btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(EditorPage), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(EditorPage), findsNothing);
    expect(find.byType(TimelinePage), findsOneWidget);
  });

  testWidgets('今日页瘦身：心语并入今日卡，搜索与筛选收进右上角图标', (tester) async {
    final state = AppState()..loading = false;
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: TimelinePage())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);

    // 独立心语卡与常驻筛选条都不再出现。
    expect(find.textContaining('今日心语 ·'), findsNothing);
    expect(find.text('整体心情'), findsNothing);
    // 今日卡在首屏。
    expect(find.byType(TodayCard), findsOneWidget);
    // 搜索入口在右上角，点开才出现搜索框与情绪筛选。
    final searchBtn = find.byKey(const ValueKey<String>('xg-search-btn'));
    expect(searchBtn, findsOneWidget);
    await tester.tap(searchBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('整体心情'), findsOneWidget);
    expect(find.text('找一找'), findsOneWidget);
  });

  testWidgets('首次启动的隐私说明页可独立渲染', (tester) async {
    await mountApp(tester, showPrivacy: true);
    expect(tester.takeException(), isNull);
    expect(find.byType(PrivacyPage), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });
}
