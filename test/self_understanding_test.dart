import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:xinguang_app/core/self_understanding.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/pages/insights_page.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/analysis_card.dart';
import 'package:xinguang_app/presentation/widgets/cooccurrence_card.dart';
import 'package:xinguang_app/presentation/widgets/emotion_lesson_sheet.dart';
import 'package:xinguang_app/presentation/widgets/mood_calendar.dart';

Diary _diary({
  required String id,
  required String content,
  int moodScore = 3,
  List<String> tags = const [],
  List<String> emotions = const [],
  int? valence,
  int? arousal,
  DateTime? createdAt,
}) {
  final now = (createdAt ?? DateTime.now()).millisecondsSinceEpoch;
  return Diary(
    id: id,
    content: content,
    moodScore: moodScore,
    tags: tags,
    emotions: emotions,
    valence: valence,
    arousal: arousal,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('V3.5 本地「读懂自己」引擎（零联网、零 AI 依赖）', () {
    test('四象限各产出不同白话解释，且不出现专业术语', () {
      final lines = {
        SelfUnderstanding.oneLine(25, 82),
        SelfUnderstanding.oneLine(25, 20),
        SelfUnderstanding.oneLine(82, 82),
        SelfUnderstanding.oneLine(82, 20),
      };
      expect(lines.length, 4);
      for (final line in lines) {
        expect(line, contains('→'));
        expect(line, isNot(contains('效价')));
        expect(line, isNot(contains('唤醒')));
        expect(line, isNot(contains('Russell')));
        expect(line, isNot(contains('Plutchik')));
      }
      expect(SelfUnderstanding.oneLine(25, 82), contains('先让身体慢下来'));
      expect(SelfUnderstanding.oneLine(25, 20), contains('不必急着振作'));
    });

    test('维度白话化覆盖舒服与力气两端', () {
      expect(SelfUnderstanding.comfortLabel(20), '心里不太舒服');
      expect(SelfUnderstanding.comfortLabel(80), '心里挺舒服');
      expect(SelfUnderstanding.energyLabel(20, valence: 25), '没什么力气');
      expect(SelfUnderstanding.energyLabel(80, valence: 25), '身体绷得有点紧');
      expect(SelfUnderstanding.energyLabel(80, valence: 82), '亮起来、节奏偏快');
      expect(SelfUnderstanding.energyLabel(20, valence: 82), '比较松弛');
    });

    test('情绪—场景共现：至少 2 篇且占该场景一半以上才展示', () {
      final diaries = [
        _diary(id: '1', content: '加班到很晚，累。', tags: const ['工作'],
            emotions: const ['fatigue']),
        _diary(id: '2', content: '又加班，疲惫不堪。', tags: const ['工作'],
            emotions: const ['fatigue']),
        _diary(id: '3', content: '加班但很开心。', tags: const ['工作'],
            emotions: const ['joy']),
        _diary(id: '4', content: '周末散步，很平静。', tags: const ['周末'],
            emotions: const ['calm']),
      ];
      final found = SelfUnderstanding.coOccurrences(diaries);
      expect(found, isNotEmpty);
      expect(found.first.scene, '加班');
      expect(found.first.emotion, 'fatigue');
      expect(found.first.count, 2);
      expect(found.first.sceneTotal, 3);
      expect(found.first.sentence, contains('加班'));
      expect(found.first.sentence, contains('疲惫'));
      // 只出现 1 次的「周末 / 平静」不得进入结果。
      expect(found.any((e) => e.scene == '周末'), isFalse);
    });

    test('样本不足时返回空，绝不硬编规律', () {
      expect(SelfUnderstanding.coOccurrences(const []), isEmpty);
      final one = [
        _diary(id: '1', content: '加班很累', tags: const ['工作'],
            emotions: const ['fatigue']),
      ];
      expect(SelfUnderstanding.coOccurrences(one), isEmpty);
    });

    test('一分钟小课 4 张，真实日记会被用作例子', () {
      final empty = SelfUnderstanding.lessons(const []);
      expect(empty.length, 4);
      expect(empty.every((c) => c.title.isNotEmpty && c.body.isNotEmpty), isTrue);
      final withDiary = SelfUnderstanding.lessons([
        _diary(id: '1', content: '今天加班到九点，心里有点委屈。',
            emotions: const ['wronged'], valence: 28, arousal: 66),
      ]);
      expect(withDiary.first.example, contains('今天加班到九点'));
      expect(withDiary.first.example, contains('委屈'));
    });
  });

  group('V3.5 读懂自己界面与 HCI', () {
    testWidgets('解读卡用白话维度与一句话解释，不出现效价/唤醒', (tester) async {
      final analysis = AiAnalysis(
        id: 'a1', diaryId: 'd1', source: 'local', provider: 'local-rules',
        model: 'offline', emotionLabel: '焦虑', emotions: const ['anxiety'],
        valence: 20, arousal: 84, intensity: 72,
        empathyText: '脑子里转个不停的时候，确实很耗人。',
        suggestionText: '把盘旋的念头一条条写下来。',
        riskFlag: 0, createdAt: DateTime.now().millisecondsSinceEpoch,
      );
      await tester.pumpWidget(
        MaterialApp(theme: XgTheme.light, home: Scaffold(body: AnalysisCard(analysis: analysis))),
      );
      expect(find.text('一句话读懂此刻'), findsOneWidget);
      expect(find.textContaining('心里不太舒服'), findsWidgets);
      expect(find.textContaining('身体绷得有点紧'), findsWidgets);
      expect(find.text('效价'), findsNothing);
      expect(find.text('唤醒'), findsNothing);
    });

    testWidgets('共现卡空态温和，有数据时展示精确次数', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: CooccurrenceCard(
              items: const [],
              onOpenLesson: () {},
            ),
          ),
        ),
      );
      expect(find.text('读懂自己 · 场景与情绪'), findsOneWidget);
      expect(find.textContaining('再多记几天'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: CooccurrenceCard(
              items: const [
                CoOccurrence(scene: '加班', emotion: 'fatigue', count: 3,
                    sceneTotal: 4, ratio: 0.75),
              ],
              onOpenLesson: () {},
            ),
          ),
        ),
      );
      expect(find.textContaining('「加班」出现的 4 篇里，有 3 篇写到了「疲惫」'),
          findsOneWidget);
    });

    testWidgets('一分钟小课可翻页并关闭', (tester) async {
      final lessons = SelfUnderstanding.lessons(const []);
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showEmotionLessonSheet(context, lessons: lessons),
                child: const Text('打开小课'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开小课'));
      await tester.pumpAndSettle();
      expect(find.text('一分钟了解自己的情绪'), findsOneWidget);
      expect(find.text('1 / 4'), findsOneWidget);
      await tester.tap(find.text('下一张'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 4'), findsOneWidget);
    });

    testWidgets('心情月历可切换月份并点选某天回看日记', (tester) async {
      tester.view.physicalSize = const Size(1080, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final now = DateTime.now();
      final diaries = [
        _diary(id: 'm1', content: '今天加班后给自己煮了热茶。',
            moodScore: 4, createdAt: now),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MoodCalendar(diaries: diaries, initialMonth: now),
            ),
          ),
        ),
      );
      expect(find.text('心情月历'), findsOneWidget);
      expect(find.text('${now.year}年${now.month}月'), findsOneWidget);
      await tester.tap(find.text('${now.day}'));
      await tester.pumpAndSettle();
      expect(find.textContaining('今天加班后给自己煮了热茶'), findsOneWidget);
      await tester.tap(find.byTooltip('上个月'));
      await tester.pumpAndSettle();
      final prevMonth = DateTime(now.year, now.month - 1, 1);
      expect(find.text('${prevMonth.year}年${prevMonth.month}月'), findsOneWidget);
    });

    testWidgets('洞察页首选「读懂自己」，再是周报与逐篇回看', (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: InsightsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      final co = tester.getCenter(find.text('读懂自己 · 场景与情绪')).dy;
      final weekly = tester.getCenter(find.text('情绪周报')).dy;
      final history = tester.getCenter(find.text('按周回看')).dy;
      expect(co, lessThan(weekly));
      expect(weekly, lessThan(history));
      expect(find.text('一分钟小课'), findsOneWidget);
    });

    testWidgets('空时间轴有明确的「写下第一篇」行动入口', (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const Scaffold(body: TimelinePage()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('写下第一篇'), findsOneWidget);
      await tester.ensureVisible(find.text('写下第一篇'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('写下第一篇'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(EditorPage), findsOneWidget);
    });
  });
}
