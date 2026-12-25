import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xinguang_app/core/emotion_model.dart';
import 'package:xinguang_app/core/regulation.dart';
import 'package:xinguang_app/core/self_care.dart';
import 'package:xinguang_app/core/self_understanding.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/data/exercise_feedback.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/app_shell.dart';
import 'package:xinguang_app/presentation/pages/calm_page.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/analysis_card.dart';

Diary _diary({
  required String id,
  required String content,
  List<String> tags = const [],
  List<String> emotions = const [],
  int moodScore = 3,
  int? valence,
  int? arousal,
}) {
  final now = DateTime.now().millisecondsSinceEpoch;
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
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('V3.6 本地情绪引擎核查与完善', () {
    test('oneLine / nextStep 与 RegulationCatalog.recommend 阈值完全一致', () {
      for (var arousal = 55; arousal <= 59; arousal++) {
        final rec = RegulationCatalog.recommend(valence: 25, arousal: arousal);
        expect(rec.key, 'grounding54321');
        expect(SelfUnderstanding.oneLine(25, arousal), contains('先补一点休息'));
        expect(SelfUnderstanding.nextStep(25, arousal), '先用五感轻轻回到当下');
      }
      for (var arousal = 60; arousal <= 64; arousal++) {
        final rec = RegulationCatalog.recommend(valence: 25, arousal: arousal);
        expect(rec.key, 'breathing478');
        expect(SelfUnderstanding.oneLine(25, arousal), contains('先让身体慢下来'));
        expect(SelfUnderstanding.nextStep(25, arousal), '先做一次呼吸练习');
      }
      final low = RegulationCatalog.recommend(valence: 25, arousal: 20);
      expect(low.key, 'grounding54321');
      expect(SelfUnderstanding.nextStep(25, 20), '先用五感轻轻回到当下');
      final bright = RegulationCatalog.recommend(valence: 82, arousal: 82);
      expect(bright.key, 'breathingBox');
      expect(SelfUnderstanding.nextStep(82, 82), '用等长呼吸把节奏稳住');
    });

    test('共现过滤情绪词标签，不出现「疲惫→疲惫」同义反复', () {
      final diaries = [
        _diary(id: '1', content: '加班到很晚。', tags: const ['疲惫', '加班'],
            emotions: const ['fatigue']),
        _diary(id: '2', content: '又加班，累。', tags: const ['疲惫', '加班'],
            emotions: const ['fatigue']),
      ];
      final found = SelfUnderstanding.coOccurrences(diaries);
      expect(found, hasLength(1));
      expect(found.first.scene, '加班');
      expect(found.first.emotion, 'fatigue');
      expect(SelfUnderstanding.scenesOf(diaries.first), isNot(contains('疲惫')));
    });

    test('同一场景最多保留一条最强搭配，避免刷屏与过度解读', () {
      final diaries = [
        _diary(id: '1', content: '加班，很累也有点焦虑。',
            emotions: const ['fatigue', 'anxiety']),
        _diary(id: '2', content: '加班，疲惫。', emotions: const ['fatigue']),
        _diary(id: '3', content: '加班，心慌。', emotions: const ['anxiety']),
      ];
      final found = SelfUnderstanding.coOccurrences(diaries);
      expect(found.where((e) => e.scene == '加班'), hasLength(1));
      expect(found.first.emotion, 'fatigue');
    });

    test('正文场景按出现位置截取，不被词典顺序挤掉', () {
      final d = _diary(
        id: '1',
        content: '周末散步看电影听歌，最后临时加班。',
      );
      final scenes = SelfUnderstanding.scenesOf(d);
      expect(scenes, hasLength(4));
      expect(scenes, contains('周末'));
      expect(scenes, contains('散步'));
      expect(scenes, isNot(contains('加班')));
    });

    testWidgets('无坐标的旧分析不臆造「一句话读懂此刻」', (tester) async {
      final analysis = AiAnalysis(
        id: 'a-old', diaryId: 'd1', source: 'local', provider: 'local-rules',
        model: 'offline', emotionLabel: '平静', emotions: const ['calm'],
        valence: null, arousal: null, intensity: 40,
        empathyText: '文字里有一种平稳的节奏。', suggestionText: '',
        riskFlag: 0, createdAt: DateTime.now().millisecondsSinceEpoch,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(body: AnalysisCard(analysis: analysis)),
        ),
      );
      expect(find.text('一句话读懂此刻'), findsNothing);
    });
  });

  group('V3.6「会照顾自己」纯逻辑', () {
    test('此刻三步的动作与推荐练习一致，无日记时给温和兜底', () {
      final steps = SelfCare.threeSteps(null);
      final rec = RegulationCatalog.recommend(
        valence: EmotionCatalog.valenceFromMood(3),
        arousal: 45,
      );
      expect(steps.exerciseKey, rec.key);
      expect(steps.empathy, isNotEmpty);
      final diaries = [
        _diary(id: 'd1', content: '加班很焦虑', emotions: const ['anxiety'],
            valence: 20, arousal: 84),
      ];
      final withDiary = SelfCare.threeSteps(diaries.first);
      expect(withDiary.exerciseKey, 'breathing478');
      expect(withDiary.empathy, EmotionCatalog.scriptFor('anxiety', 'd1').first);
    });

    test('我的有效工具按「对我有用」排序，且不显示考评数字', () {
      final base = RegulationCatalog.exercises;
      final ranked = SelfCare.rankExercises(base, {'grounding54321': 2});
      expect(ranked.first.key, 'grounding54321');
      expect(SelfCare.toolBadge('grounding54321', const {'grounding54321': 2},
          const {'grounding54321': 3}), '你标记过有用');
      expect(SelfCare.toolBadge('breathing478', const {},
          const {'breathing478': 2}), '用过 2 次');
      expect(SelfCare.toolBadge('breathingBox', const {}, const {}), isNull);
    });

    test('轻反馈本地持久化', () async {
      final first = await const ExerciseFeedback().record('breathing478',
          markedHelpful: true);
      expect(first.used['breathing478'], 1);
      expect(first.helpful['breathing478'], 1);
      final loaded = await ExerciseFeedback.load();
      expect(loaded.helpful['breathing478'], 1);
      final second = await loaded.record('breathing478');
      expect(second.used['breathing478'], 2);
      expect(second.helpful['breathing478'], 1);
    });
  });

  group('V3.6 FAB 滚动避让与编辑页引导', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('向下浏览收起写日记按钮，向上回看或切 Tab 恢复', (tester) async {
      tester.view.physicalSize = const Size(1080, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = AppState();
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const AppShell()),
        ),
      );
      await tester.tap(find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('设置'),
      ));
      await settle(tester);

      bool ignoring() => tester.widget<IgnorePointer>(
            find.ancestor(
              of: find.byType(FloatingActionButton),
              matching: find.byType(IgnorePointer),
            ).first,
          ).ignoring;

      expect(ignoring(), isFalse);
      await tester.drag(find.byType(ListView).first, const Offset(0, -420));
      await settle(tester);
      expect(ignoring(), isTrue, reason: '向下浏览时写日记按钮应避让');

      await tester.drag(find.byType(ListView).first, const Offset(0, 420));
      await settle(tester);
      expect(ignoring(), isFalse, reason: '向上回看时写日记按钮应恢复');

      await tester.drag(find.byType(ListView).first, const Offset(0, -420));
      await settle(tester);
      await tester.tap(find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('心光'),
      ));
      await settle(tester);
      expect(ignoring(), isFalse, reason: '切 Tab 后应复位显示');
    });

    testWidgets('编辑页三问引导默认折叠，展开点击即插入正文', (tester) async {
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
      await settle(tester);
      expect(find.text('不知道写什么？三问引导'), findsOneWidget);
      expect(find.text(SelfCare.writingPrompts.first), findsNothing);
      await tester.tap(find.text('不知道写什么？三问引导'));
      await settle(tester);
      expect(find.text(SelfCare.writingPrompts.first), findsOneWidget);
      expect(find.text(SelfCare.writingPrompts[1]), findsOneWidget);
      expect(find.text(SelfCare.writingPrompts[2]), findsOneWidget);
      await tester.tap(find.text(SelfCare.writingPrompts.first));
      await settle(tester);
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller!.text, contains(SelfCare.writingPrompts.first));
      expect(find.text('补充：标签（可选）'), findsOneWidget);
    });

    testWidgets('急救练习完成后「对我有用」写入本地反馈', (tester) async {
      tester.view.physicalSize = const Size(1080, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const CalmPage()),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('5-4-3-2-1 感官着陆'));
      await settle(tester);
      final items = [
        '看见 5 样东西', '摸到 4 种触感', '听到 3 种声音',
        '闻到 2 种气味', '尝到 1 种味道',
      ];
      for (final item in items) {
        await tester.tap(find.textContaining(item));
        await settle(tester);
      }
      expect(find.text('对我有用'), findsOneWidget);
      await tester.tap(find.text('对我有用'));
      await settle(tester);
      expect(find.textContaining('已记下'), findsOneWidget);
      final feedback = await ExerciseFeedback.load();
      expect(feedback.helpful['grounding54321'], 1);
    });

    testWidgets('保存后弹窗选「留一句给未来」会写入自有心语池', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = _QuoteFakeState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const EditorPage()),
        ),
      );
      await settle(tester);
      await tester.enterText(
        find.byType(TextField).first,
        '今天给自己煮了一杯热茶。慢慢坐下来，心里松了一点。',
      );
      await settle(tester);
      await tester.tap(find.text('保存'));
      await settle(tester);
      expect(find.text('给未来的自己留一句？'), findsOneWidget);
      expect(find.text('留一句给未来'), findsOneWidget);
      expect(find.text('不用了，返回'), findsOneWidget);
      await tester.tap(find.text('留一句给未来'));
      await settle(tester);
      expect(state.savedQuotes, isNotEmpty);
      expect(state.savedQuotes.first, '今天给自己煮了一杯热茶');
    });
  });
}

/// 仅覆盖持久化调用的测试替身，用于验证「留一句给未来的自己」的写入链路。
class _QuoteFakeState extends AppState {
  final List<String> savedQuotes = [];

  @override
  Future<Diary> saveDiary({
    String? id,
    required String content,
    required int moodScore,
    required List<String> tags,
    List<String> emotions = const [],
    int? valence,
    int? arousal,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    return Diary(
      id: id ?? 'fake-diary',
      content: content.trim(),
      moodScore: moodScore.clamp(1, 5),
      tags: tags,
      emotions: emotions,
      valence: valence,
      arousal: arousal,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<PersonalQuote> savePersonalQuote({
    required String diaryId,
    required String text,
  }) async {
    savedQuotes.add(text);
    return PersonalQuote(
      id: 'q-fake',
      diaryId: diaryId,
      text: text,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
  }
}
