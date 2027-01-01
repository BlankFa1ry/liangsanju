import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/presentation/pages/calm_page.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/pages/settings_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/xg_button.dart';
import 'package:xinguang_app/presentation/widgets/xg_toast.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => XgTheme.apply(XgTheme.defaultKey));

  group('V1.1.1 第二轮真机反馈', () {
    testWidgets('轻提示走顶部玻璃胶囊，不再出现黑底 SnackBar', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showXgToast(context, '已保存图片：/tmp/a.png'),
                  child: const Text('弹提示'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('弹提示'));
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.text('已保存图片：/tmp/a.png'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      final y = tester.getCenter(find.text('已保存图片：/tmp/a.png')).dy;
      expect(y, lessThan(160));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('已保存图片：/tmp/a.png'), findsNothing);
    });

    testWidgets('切主题后设置页会随主题整页重建，墨夜静下纸面变深', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      XgTheme.apply('sage');
      final sageInk = XgTheme.textMain;
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: AnimatedBuilder(
            animation: state,
            builder: (context, _) =>
                MaterialApp(theme: XgTheme.light, home: const SettingsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Color? titleColor() => tester.widget<Text>(find.text('设置').first).style?.color;
      final before = titleColor();
      expect(before, sageInk);

      await state.setTheme('apricot');
      await tester.pumpAndSettle();
      final apricot = titleColor();
      expect(apricot, isNot(before));
      expect(apricot, const Color(0xFF2B2421));

      await state.setTheme('night');
      await tester.pumpAndSettle();
      expect(titleColor(), const Color(0xFFEAF2F0));
      expect(XgTheme.paperBg.computeLuminance(), lessThan(0.2));
      expect(XgTheme.paperInk.computeLuminance(), greaterThan(0.5));
    });

    testWidgets('急救完成态底部留出底栏高度，记下此刻可滚出来点到', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 2;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = AppState();
      state.loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const CalmPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('5-4-3-2-1 感官着陆'));
      await tester.pumpAndSettle();
      final labels = ['看见 5 样东西', '摸到 4 种触感', '听到 3 种声音', '闻到 2 种气味', '尝到 1 种味道'];
      for (final label in labels) {
        await tester.scrollUntilVisible(find.textContaining(label), 120);
        await tester.tap(find.textContaining(label));
        await tester.pumpAndSettle();
      }
      final list = tester.widget<ListView>(find.byType(ListView).first);
      expect(list.padding!.resolve(TextDirection.ltr).bottom, greaterThanOrEqualTo(160));
      await tester.scrollUntilVisible(find.text('记下此刻'), 160);
      await tester.pumpAndSettle();
      expect(find.text('记下此刻'), findsOneWidget);
      expect(tester.getCenter(find.text('记下此刻')).dy, lessThan(960 - 92));
      final doneBtn = tester.widget<XgButton>(
        find.ancestor(
          of: find.text('记下此刻'),
          matching: find.byType(XgButton),
        ),
      );
      expect(doneBtn.variant, XgButtonVariant.tonal);
    });

    testWidgets('编辑页「写完了 / 保存」按钮统一为柔和 tonal 胶囊', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const EditorPage()),
        ),
      );
      await tester.pumpAndSettle();
      final finish = tester.widget<XgButton>(
        find.byKey(const ValueKey<String>('editor-finish-btn')),
      );
      expect(finish.label, '写完了');
      expect(finish.variant, XgButtonVariant.tonal);
    });
  });
}
