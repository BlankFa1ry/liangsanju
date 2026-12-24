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
    expect(find.text('时间轴'), findsOneWidget);
    expect(find.text('统计'), findsOneWidget);
    expect(find.text('急救'), findsOneWidget);
    expect(find.text('洞察'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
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
      '统计': StatsPage,
      '急救': CalmPage,
      '洞察': InsightsPage,
      '设置': SettingsPage,
      '时间轴': TimelinePage,
    };
    for (final entry in expectedPages.entries) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(entry.key),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull, reason: '切到「${entry.key}」时抛异常');
      expect(find.byType(entry.value), findsOneWidget,
          reason: '「${entry.key}」对应页面未渲染');
      expect(find.byType(ErrorWidget), findsNothing);
    }
  });

  testWidgets('从主屏可进入写日记页并返回（XgPageRoute 转场）', (tester) async {
    await mountApp(tester);

    await tester.tap(find.text('写日记'));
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

  testWidgets('首次启动的隐私说明页可独立渲染', (tester) async {
    await mountApp(tester, showPrivacy: true);
    expect(tester.takeException(), isNull);
    expect(find.byType(PrivacyPage), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });
}
