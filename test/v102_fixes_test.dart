import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/presentation/pages/calm_page.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/pages/insights_page.dart';
import 'package:xinguang_app/presentation/pages/settings_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/xg_page.dart';

void main() {
  group('V1.0.2 急救页系统返回', () {
    testWidgets('练习中点系统返回只收起练习，回到急救主界面', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = AppState()..loading = false;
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
      expect(find.textContaining('看见 5 样东西'), findsOneWidget);

      // 模拟 Android 系统返回键 / 侧滑返回。
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('看见 5 样东西'), findsNothing);
      expect(find.text('我的练习工具'), findsOneWidget);
      expect(find.text('此刻三步 · 先陪陪身体'), findsOneWidget);
    });

    testWidgets('练习页左上返回同样回到急救主界面', (tester) async {
      final state = AppState()..loading = false;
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
      await tester.tap(find.byTooltip('返回急救'));
      await tester.pumpAndSettle();
      expect(find.textContaining('看见 5 样东西'), findsNothing);
      expect(find.text('我的练习工具'), findsOneWidget);
    });
  });

  group('V1.0.2 设置页大卡布局', () {
    testWidgets('5 个分类都做成大卡片，800x600 下可直接点到', (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const SettingsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(XgCard), findsNWidgets(5));
      for (final label in ['AI 与智能', '提醒与小组件', '个性化', '隐私与数据', '关于我']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.textContaining('两三句 V1.0.2'), findsOneWidget);

      // 大卡不是原来那种矮 ListTile：每张卡都至少 140 高。
      final tile = find.ancestor(
        of: find.text('隐私与数据'),
        matching: find.byType(InkWell),
      );
      expect(tile, findsWidgets);
      final size = tester.getSize(tile.first);
      expect(size.height, greaterThanOrEqualTo(140));
      expect(size.width, greaterThanOrEqualTo(140));

      // 「个性化」在首屏可见且可点进二级页。
      await tester.tap(find.text('个性化'));
      await tester.pumpAndSettle();
      expect(find.text('收藏的心语'), findsOneWidget);
    });
  });

  group('V1.0.2 洞察页整理', () {
    testWidgets('分区分明：读懂自己 → 每周回顾 → 按周回看 → 带去求助，卡片统一 XgCard', (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const InsightsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(XgCard), findsWidgets);
      expect(find.byType(Card), findsNothing);

      final sections = ['读懂自己', '每周回顾', '按周回看'];
      for (final s in sections) {
        expect(find.text(s), findsOneWidget, reason: '缺少分区：$s');
      }
      for (var i = 0; i < sections.length - 1; i++) {
        final a = tester.getCenter(find.text(sections[i])).dy;
        final b = tester.getCenter(find.text(sections[i + 1])).dy;
        expect(a, lessThan(b), reason: '${sections[i]} 应在 ${sections[i + 1]} 上方');
      }
      expect(find.text('情绪周报'), findsOneWidget);
      expect(find.text('生成本周总结'), findsOneWidget);

      // 低频的「带去求助」收在页尾，滚动即可看到。
      await tester.dragUntilVisible(
        find.text('给医生看的一页纸'),
        find.byType(ListView).first,
        const Offset(0, -160),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('带去求助'), findsOneWidget);
      expect(find.text('给医生看的一页纸'), findsOneWidget);
    });
  });

  group('V1.0.2 编辑页情绪浮现触发机制', () {
    testWidgets('写 1–3 个字时提示还差几个字；点「写完了」立即浮现情绪', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const EditorPage()),
        ),
      );
      await tester.pumpAndSettle();

      // 初始就明确告诉用户触发方式。
      expect(find.textContaining('停笔 1 秒，情绪会自动浮现'), findsOneWidget);
      expect(find.text('写完了'), findsOneWidget);

      // 只写 2 个字：停 1.3 秒不会自动浮现，但提示补足 4 个字。
      await tester.enterText(
        find.byKey(const ValueKey<String>('editor-content')),
        '难过',
      );
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.text('今天大概是'), findsNothing);
      expect(find.textContaining('至少 4 个'), findsOneWidget);

      // 点「写完了」立即触发分析，情绪区浮现，按钮变为「保存」。
      await tester.tap(find.byKey(const ValueKey<String>('editor-finish-btn')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pumpAndSettle();
      expect(find.text('今天大概是'), findsOneWidget);
      expect(find.text('保存'), findsOneWidget);
    });

    testWidgets('写满 4 个字后，提示马上说清「停 1 秒自动浮现 / 点写完了立即查看」', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const EditorPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('editor-content')),
        '今天有点累',
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('写完停 1 秒，情绪自动浮现'), findsOneWidget);
    });
  });

  group('V1.0.2 录音转文字 release 回归', () {
    test('release 混淆保留 sherpa-onnx 类与字段，避免 JNI 反射失败', () {
      final rules = File('android/app/proguard-rules.pro').readAsStringSync();
      expect(rules, contains('-keep class com.k2fsa.sherpa.onnx.** { *; }'));
      final gradle =
          File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('proguard-rules.pro'));
      expect(File('android/app/libs/sherpa-onnx-1.13.8.jar').existsSync(), isTrue);
      expect(
        File('android/app/src/main/jniLibs/arm64-v8a/libsherpa-onnx-jni.so')
            .existsSync(),
        isTrue,
      );
    });
  });
}
