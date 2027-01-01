import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:xinguang_app/core/keyword_extractor.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/emotion_picker.dart';
import 'package:xinguang_app/core/local_emotion.dart';
import 'package:xinguang_app/data/backup_service.dart';
import 'package:xinguang_app/domain/entities.dart';

/// 核心纯逻辑单元测试：无需平台插件，可直接跑 `flutter test`。
void main() {
  group('本地情绪引擎（V3 维度常模 + 语言学修饰）', () {
    test('识别危机信号并标记风险', () {
      expect(LocalEmotion.hasCrisisSignal('最近真的不想活了'), isTrue);
      expect(LocalEmotion.hasCrisisSignal('今天天气很好，心情平静'), isFalse);

      final result = LocalEmotion.estimate('我有点不想活了', 'd1', moodScore: 1);
      expect(result.source, 'local');
      expect(result.riskFlag, 1);
      expect(result.emotions, ['need_support']);
      expect(result.emotionLabel, '需要支持');
      expect(result.valence, 8);
    });

    test('自评分决定效价锚点，低落与愉悦不再都是平静', () {
      const text = '下午去楼下走了走，买了杯咖啡。';
      final low = LocalEmotion.estimate(text, 'd-low', moodScore: 1);
      final high = LocalEmotion.estimate(text, 'd-high', moodScore: 5);
      expect(low.emotionLabel, '难过');
      expect(high.emotionLabel, '开心');
      expect(high.valence! - low.valence!, greaterThan(50));
      expect(low.empathyText, isNot(high.empathyText));
      expect(low.suggestionText, isNot(high.suggestionText));
    });

    test('文本词典识别具体 Plutchik 情绪', () {
      final detected = LocalEmotion.detectEmotions('今天很焦虑，压力好大，睡不着');
      expect(detected.containsKey('anxiety'), isTrue);
      final angry = LocalEmotion.estimate('太生气了，凭什么这样', 'd-ang', moodScore: 2);
      expect(angry.emotions, contains('anger'));
      expect(angry.arousal!, greaterThan(60));
    });

    test('同类情绪不同日记轮换差异化文案', () {
      final texts = <String>{};
      for (var i = 0; i < 8; i++) {
        texts.add(
          LocalEmotion.estimate('有点难过', 'diary-$i', moodScore: 2).empathyText,
        );
      }
      expect(texts.length, greaterThan(1));
    });
  });

  group('加密备份与恢复', () {
    test('明文 JSON 兼容 V1 并原样解析', () {
      final data = {'app': '心光', 'version': 1, 'diaries': [{'id': 'a'}]};
      final encoded = BackupService.encode(data);
      final decoded = BackupService.decode(encoded);
      expect(decoded['diaries'], [
        {'id': 'a'},
      ]);
    });

    test('AES-256-GCM 加密往返与错误密码拦截', () {
      final data = {
        'app': '心光',
        'version': 2,
        'diaries': [
          {'id': 'a', 'content': '今天很平静'},
        ],
      };
      final encoded = BackupService.encode(data, password: 'my-secret');
      expect(encoded.contains('xinguang-encrypted-v1'), isTrue);
      expect(encoded.contains('今天很平静'), isFalse);
      final decoded = BackupService.decode(encoded, password: 'my-secret');
      expect((decoded['diaries'] as List).first['content'], '今天很平静');
      expect(
        () => BackupService.decode(encoded, password: 'wrong'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('实体、配置与关键词', () {
    test('日记序列化往返保留二维坐标与情绪', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final diary = Diary(
        id: 'id-1',
        content: '写点什么',
        moodScore: 4,
        tags: const ['工作', '感恩'],
        emotions: const ['joy', 'gratitude'],
        valence: 82,
        arousal: 55,
        createdAt: now,
        updatedAt: now,
      );
      final restored = Diary.fromMap(diary.toMap());
      expect(restored.tags, ['工作', '感恩']);
      expect(restored.emotions, ['joy', 'gratitude']);
      expect(restored.valence, 82);
      expect(restored.arousal, 55);
    });

    test('Base URL 归一化为 chat/completions', () {
      const base = AiConfig(
        baseUrl: 'https://api.example.com/v1/',
        apiKey: 'sk-test',
        model: 'demo',
        autoAnalyze: false,
        confirmBeforeUpload: true,
      );
      expect(base.completionsUrl, 'https://api.example.com/v1/chat/completions');
      expect(base.isConfigured, isTrue);
    });

    test('关键词提取输出高频中文词', () {
      final words = KeywordExtractor.extract([
        '今天开会很累，开会到很晚，回家只想休息。',
        '开会累了一天，晚饭后休息了一会儿。',
      ]);
      expect(words.containsKey('开会'), isTrue);
      expect(words['开会'], 3);
    });
  });

  group('时间轴灰屏回归（V2.1）', () {
    testWidgets('时间轴页面可正常构建，不因中文日期格式抛异常', (tester) async {
      final state = AppState();
      state.loading = false;
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const Scaffold(body: TimelinePage()),
          ),
        ),
      );
      // 今日卡星标呼吸动画持续运行，不能用 pumpAndSettle，改为有限时长推进。
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('今日心语 ·'), findsNothing);
      expect(find.byKey(const ValueKey<String>('xg-search-btn')), findsOneWidget);
      expect(find.textContaining('今天，想对自己说点什么'), findsOneWidget);
    });
  });

  group('一次性情绪录入（V3）', () {
    test('大方向与具体词一次换算二维坐标与白话结论', () {
      final low = EmotionPicker.deriveCoordinates(
        macroKey: 'tense',
        emotions: const {'anxiety'},
        moodScore: 2,
      );
      final high = EmotionPicker.deriveCoordinates(
        macroKey: 'light',
        emotions: const {'joy'},
        moodScore: 5,
      );
      final onlyMacro = EmotionPicker.deriveCoordinates(
        macroKey: 'slow',
        moodScore: 3,
      );
      expect(low.$1, lessThan(45));
      expect(low.$2, greaterThan(65));
      expect(high.$1, greaterThan(70));
      expect(high.$2, greaterThan(45));
      expect(onlyMacro.$1, greaterThan(55));
      expect(onlyMacro.$2, lessThan(30));
      expect(EmotionPicker.describe(low.$1, low.$2), contains('绷得有点紧'));
      expect(EmotionPicker.describe(high.$1, high.$2), contains('轻快'));
    });

    testWidgets('四个大方向本身可点选并即时生成坐标', (tester) async {
      String? macro;
      var emotions = <String>{};
      var valence = 50;
      var arousal = 45;
      final ctrl = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => EmotionPicker(
                contentCtrl: ctrl,
                moodScore: 3,
                macroKey: macro,
                selected: emotions,
                valence: valence,
                arousal: arousal,
                onMacroChanged: (v) => setState(() => macro = v),
                onEmotionsChanged: (v) => setState(() => emotions = v),
                onValenceChanged: (v) => setState(() => valence = v),
                onArousalChanged: (v) => setState(() => arousal = v),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('轻快一点'), findsOneWidget);
      await tester.tap(find.text('轻快一点'));
      await tester.pumpAndSettle();
      expect(macro, 'light');
      expect(valence, greaterThan(70));
      await tester.tap(find.text('绷着 / 不舒服'));
      await tester.pumpAndSettle();
      expect(macro, 'tense');
      expect(arousal, greaterThan(70));
      ctrl.dispose();
    });

    testWidgets('选定大方向后，更贴近的词可以逐个选中并累积', (tester) async {
      Future<void> tapWord(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      String? macro;
      var emotions = <String>{};
      var valence = 50;
      var arousal = 45;
      final ctrl = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => EmotionPicker(
                  contentCtrl: ctrl,
                  moodScore: 3,
                  macroKey: macro,
                  selected: emotions,
                  valence: valence,
                  arousal: arousal,
                  onMacroChanged: (v) => setState(() => macro = v),
                  onEmotionsChanged: (v) => setState(() => emotions = v),
                  onValenceChanged: (v) => setState(() => valence = v),
                  onArousalChanged: (v) => setState(() => arousal = v),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('绷着 / 不舒服'));
      await tester.pumpAndSettle();
      await tapWord('焦虑');
      expect(emotions, contains('anxiety'));
      await tapWord('压力');
      expect(emotions, containsAll(['anxiety', 'stress']));
      ctrl.dispose();
    });

    testWidgets('未选大方向点具体词后，其他方向的词仍可继续挑选', (tester) async {
      Future<void> tapWord(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      String? macro;
      var emotions = <String>{};
      var valence = 50;
      var arousal = 45;
      final ctrl = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => EmotionPicker(
                  contentCtrl: ctrl,
                  moodScore: 3,
                  macroKey: macro,
                  selected: emotions,
                  valence: valence,
                  arousal: arousal,
                  onMacroChanged: (v) => setState(() => macro = v),
                  onEmotionsChanged: (v) => setState(() => emotions = v),
                  onValenceChanged: (v) => setState(() => valence = v),
                  onArousalChanged: (v) => setState(() => arousal = v),
                ),
              ),
            ),
          ),
        ),
      );
      await tapWord('焦虑');
      expect(emotions, contains('anxiety'));
      expect(macro, isNull);
      await tapWord('难过');
      expect(emotions, containsAll(['anxiety', 'sadness']));
      expect(macro, isNull);
      expect(valence, lessThan(50));
      ctrl.dispose();
    });

    testWidgets('预选「难过」的旧日记可取消该词并改选其他细项', (tester) async {
      Future<void> tapWord(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      var emotions = <String>{'sadness'};
      var valence = 50;
      var arousal = 45;
      final ctrl = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => EmotionPicker(
                  contentCtrl: ctrl,
                  moodScore: 2,
                  macroKey: 'heavy',
                  selected: emotions,
                  valence: valence,
                  arousal: arousal,
                  onMacroChanged: (_) {},
                  onEmotionsChanged: (v) => setState(() => emotions = v),
                  onValenceChanged: (v) => setState(() => valence = v),
                  onArousalChanged: (v) => setState(() => arousal = v),
                ),
              ),
            ),
          ),
        ),
      );
      expect(emotions, contains('sadness'));
      await tapWord('难过');
      expect(emotions, isNot(contains('sadness')));
      await tapWord('开心');
      expect(emotions, contains('joy'));
      await tapWord('疲惫');
      expect(emotions, containsAll(['joy', 'fatigue']));
      expect(valence, greaterThan(50));

      // 「清空已选」可一键解除旧日记带入的预选
      await tapWord('清空已选');
      expect(emotions, isEmpty);
      ctrl.dispose();
    });
  });
}
