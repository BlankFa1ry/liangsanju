import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xinguang_app/main.dart';
import 'package:xinguang_app/presentation/pages/calm_page.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/pages/insights_page.dart';
import 'package:xinguang_app/presentation/pages/privacy_page.dart';
import 'package:xinguang_app/presentation/pages/settings_page.dart';
import 'package:xinguang_app/presentation/pages/stats_page.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/providers.dart';

/// 整应用冒烟测试：直接挂载真实的 XingGuangApp（含 MaterialApp / Locale 解析 /
/// AppShell / NavigationBar / 页面路由），防止「单个页面测试全绿、整包安装全灰」
/// 这类只在完整应用树才暴露的问题再次漏过。
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> mountApp(WidgetTester tester, {bool showPrivacy = false}) async {
    // 整应用冒烟保持 loading 态，避免 PC 端无 sqflite 实现时统计页访问数据库；
    // 页面内容级断言改由下方单独挂载 TimelinePage 的用例覆盖。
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
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final label in ['今日', '趋势', '急救', '洞察', '设置']) {
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
    // V3.5 HCI：顶部标题与底部导航同名，避免「情绪趋势 / 统计」两套叫法。
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('今日')),
        findsOneWidget);
    // 默认落在时间轴，页面真实渲染（不是 ErrorWidget 灰屏）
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

    final expectedPages = <String, Type>{
      '趋势': StatsPage,
      '急救': CalmPage,
      '洞察': InsightsPage,
      '设置': SettingsPage,
      '今日': TimelinePage,
    };
    for (final entry in expectedPages.entries) {
      final navItem = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(entry.key),
      );
      await tester.tap(navItem);
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull, reason: '切到「${entry.key}」时抛异常');
      expect(find.byType(entry.value), findsOneWidget,
          reason: '「${entry.key}」对应页面未渲染');
      // V3.5 HCI：写日记核心入口在每个 Tab 都常驻，一步可触达。
      expect(find.byKey(const ValueKey<String>('xg-fab')), findsOneWidget,
          reason: '「${entry.key}」缺少写日记入口');
      expect(find.descendant(of: find.byType(AppBar), matching: find.text(entry.key)),
          findsOneWidget, reason: '顶部标题与底部「${entry.key}」不一致');
      expect(find.byType(ErrorWidget), findsNothing);
    }
  });

  testWidgets('从主屏可进入写日记页并返回（XgPageRoute 转场）', (tester) async {
    await mountApp(tester);

    await tester.tap(find.byKey(const ValueKey<String>('xg-fab')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(EditorPage), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(EditorPage), findsNothing);
    expect(find.byType(TimelinePage), findsOneWidget);
  });

  testWidgets('时间轴不再有情绪方向行，整体心情与搜索框保持间距', (tester) async {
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

    expect(find.text('全部情绪'), findsNothing);
    expect(find.text('轻快一点'), findsNothing);
    expect(find.text('绷着 / 不舒服'), findsNothing);
    expect(find.text('整体心情'), findsOneWidget);
    expect(find.text('低落'), findsOneWidget);

    final search = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == '搜索日记正文、标签或情绪词…',
    );
    expect(search, findsOneWidget);
    final gap = tester.getCenter(find.text('整体心情')).dy -
        tester.getCenter(search).dy;
    expect(gap, greaterThan(20), reason: '整体心情标题不应紧贴搜索框');
  });

  testWidgets('首次启动的隐私说明页可独立渲染', (tester) async {
    await mountApp(tester, showPrivacy: true);
    expect(tester.takeException(), isNull);
    expect(find.byType(PrivacyPage), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });
}
