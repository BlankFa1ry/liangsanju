import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xinguang_app/core/regulation.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('V1.0.1 急救练习工具', () {
    test('新增 1 分钟快呼吸与四个不靠呼吸的练习，共 8 项', () {
      final keys = RegulationCatalog.exercises.map((e) => e.key).toList();
      expect(keys.length, greaterThanOrEqualTo(8));
      for (final k in [
        'breathing478',
        'breathingBox',
        'breathingQuick',
        'bodyScan',
        'emotionNaming',
        'progressiveRelax',
        'threeGoodThings',
        'grounding54321',
      ]) {
        expect(keys, contains(k));
      }
      expect(RegulationCatalog.breathingQuick.key, 'quick');
      expect(RegulationCatalog.breathingQuick.rounds, lessThanOrEqualTo(10));
      expect(RegulationCatalog.breathingQuick.rounds, greaterThanOrEqualTo(4));
    });
  });

  group('V1.0.1 录音转文字（离线小模型通道）', () {
    const audioChannel = MethodChannel('com.xinguang.xinguang_app/audio');
    late Directory tmp;
    late File wav;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('xg_voice_test');
      wav = File('${tmp.path}/voice_test.wav');
      await wav.writeAsBytes(List<int>.filled(64, 0));
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'voice_notes_v1',
        jsonEncode({
          'd-voice': {'path': wav.path, 'ms': 4200},
        }),
      );
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, null);
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });

    Diary diary(String content) {
      final now = DateTime.now().millisecondsSinceEpoch;
      return Diary(
        id: 'd-voice',
        content: content,
        moodScore: 3,
        tags: const [],
        createdAt: now,
        updatedAt: now,
      );
    }

    Future<void> mount(WidgetTester tester, Diary d) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: AppState()..loading = false,
          child: MaterialApp(
            theme: XgTheme.light,
            home: EditorPage(diary: d),
          ),
        ),
      );
      // 读取语音便签涉及真实文件 IO，给事件循环一点时间。
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('点「转成文字」把语音写进正文，停顿后自动浮现情绪', (tester) async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call.method);
        if (call.method == 'transcribe') {
          final args = call.arguments as Map;
          expect(args['path'], wav.path);
          return '今天有点累，想早点休息';
        }
        return null;
      });

      await mount(tester, diary('刚刚录了一段。'));
      expect(find.textContaining('语音便签'), findsOneWidget);
      final btn = find.byKey(const ValueKey<String>('editor-transcribe-btn'));
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(calls, contains('transcribe'));
      final tf = tester.widget<TextField>(
        find.byKey(const ValueKey<String>('editor-content')),
      );
      expect(tf.controller!.text, contains('今天有点累，想早点休息'));

      // 转写写入正文后同样触发停顿分析，情绪区以涟漪浮现。
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pumpAndSettle();
      expect(find.text('此刻更像哪一类？'), findsOneWidget);
    });

    testWidgets('转写失败给出温和提示，正文不被改动', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async {
        if (call.method == 'transcribe') return null;
        return null;
      });

      await mount(tester, diary('保持原样。'));
      final btn = find.byKey(const ValueKey<String>('editor-transcribe-btn'));
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(find.text('这段语音暂时没转出来，再说一次试试'), findsOneWidget);
      final tf = tester.widget<TextField>(
        find.byKey(const ValueKey<String>('editor-content')),
      );
      expect(tf.controller!.text, '保持原样。');
    });
  });
}
