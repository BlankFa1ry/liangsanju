import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const audioChannel = MethodChannel('com.xinguang.xinguang_app/audio');
  const codec = StandardMethodCodec();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, null);
  });

  Future<void> emit(Map<String, Object?> args) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      audioChannel.name,
      codec.encodeMethodCall(MethodCall('onAsrEvent', args)),
      (_) {},
    );
  }

  Future<AppState> mountEditor(WidgetTester tester) async {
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
        child: MaterialApp(
          theme: XgTheme.light,
          home: const EditorPage(),
        ),
      ),
    );
    await tester.pump();
    return state;
  }

  void mockRecorder({int session = 7}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, (call) async {
      switch (call.method) {
        case 'warmUpAsr':
          return true;
        case 'requestPermission':
          return true;
        case 'startRecording':
          return {'path': '/tmp/xg_voice_$session.wav', 'session': session};
        case 'stopRecording':
          return 3200;
        default:
          return null;
      }
    });
  }

  testWidgets('录音中边说边出字：partial 逐字长进正文，final 收尾后保留语音便签', (tester) async {
    mockRecorder();
    await mountEditor(tester);

    final mic = find.byKey(const ValueKey<String>('editor-mic-btn'));
    await tester.tap(mic);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('正在听，边说边出字'), findsOneWidget);
    expect(find.textContaining('开口说，文字会跟着声音'), findsOneWidget);

    // 录音过程中依次收到两段累计识别结果，正文不能重复拼接。
    await emit({
      'session': 7,
      'type': 'partial',
      'text': '今天',
      'message': null,
    });
    await tester.pump();
    await emit({
      'session': 7,
      'type': 'partial',
      'text': '今天有点累',
      'message': null,
    });
    await tester.pump();

    final tf = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('editor-content')),
    );
    expect(tf.controller!.text, '今天有点累');
    expect(find.textContaining('正在听 · 00:0'), findsNothing);

    await emit({
      'session': 7,
      'type': 'final',
      'text': '今天有点累，想早点休息',
      'message': null,
    });
    await tester.pump();

    // 点停止，原生在 final 之后返回时长。
    await tester.tap(find.text('停止'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tf.controller!.text, '今天有点累，想早点休息');
    expect(find.textContaining('语音便签'), findsOneWidget);
    expect(find.textContaining('已边说边转成文字'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('editor-transcribe-btn')),
      findsOneWidget,
    );
  });

  testWidgets('实时转写失败有明确提示，仍保留录音可稍后手动转', (tester) async {
    mockRecorder(session: 9);
    await mountEditor(tester);

    await tester.tap(find.byKey(const ValueKey<String>('editor-mic-btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await emit({
      'session': 9,
      'type': 'error',
      'text': '',
      'message': '模型加载失败',
    });
    await tester.pump();
    expect(find.textContaining('本机转文字暂时不可用'), findsWidgets);

    await tester.tap(find.text('停止'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('语音便签'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('editor-transcribe-btn')),
      findsOneWidget,
    );
  });

  testWidgets('已有正文时录音，实时文字另起一行接在后面', (tester) async {
    mockRecorder(session: 11);
    await mountEditor(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('editor-content')),
      '保持原样',
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('editor-mic-btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await emit({
      'session': 11,
      'type': 'partial',
      'text': '补一句',
      'message': null,
    });
    await tester.pump();

    final tf = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('editor-content')),
    );
    expect(tf.controller!.text, '保持原样\n补一句');

    await tester.tap(find.text('停止'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  });
}
