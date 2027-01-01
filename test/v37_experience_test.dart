import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/pages/insights_page.dart';
import 'package:xinguang_app/presentation/pages/settings_page.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/mood_calendar.dart';
import 'package:xinguang_app/presentation/widgets/mood_selector.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

Diary _diary({
  required String id,
  required String content,
  required int moodScore,
  required DateTime createdAt,
}) {
  return Diary(
    id: id,
    content: content,
    moodScore: moodScore,
    tags: const [],
    emotions: const ['calm'],
    createdAt: createdAt.millisecondsSinceEpoch,
    updatedAt: createdAt.millisecondsSinceEpoch,
  );
}

class _TimelineFakeState extends AppState {
  final List<Diary> _items;
  _TimelineFakeState(this._items) {
    loading = false;
  }

  @override
  List<Diary> get diaries => _items;

  @override
  List<Diary> get filteredDiaries => _items;
}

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
      id: 'q-${savedQuotes.length}',
      diaryId: diaryId,
      text: text,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

void main() {
  group('V3.7 编辑页减负', () {
    testWidgets('正文停顿后自动识别，无需点按钮即可写入情绪与整体心情',
        (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: EditorPage()),
        ),
      );
      await settle(tester);
      expect(find.byType(MoodSelector), findsNothing);
      await tester.enterText(
        find.byType(TextField).first,
        '今天心里沉沉的，有点难过，什么都不想做',
      );
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 1000));
      await settle(tester);
      expect(find.byType(MoodSelector), findsOneWidget);
      expect(find.text('今天大概是'), findsOneWidget);
      expect(find.textContaining('识别到 '), findsWidgets);
      expect(find.textContaining('（自动）'), findsWidgets);
    });

    testWidgets('标签默认折叠，点开才显示用途说明与快捷标签', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: AppState()..loading = false,
          child: MaterialApp(theme: XgTheme.light, home: EditorPage()),
        ),
      );
      await tester.enterText(find.byType(TextField).first, '今天有一点点累，但还算过得去');
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 1000));
      await settle(tester);
      expect(find.text('补充：标签（可选）'), findsOneWidget);
      expect(find.text('#工作'), findsNothing);
      await tester.tap(find.text('补充：标签（可选）'));
      await settle(tester);
      expect(find.text('#工作'), findsOneWidget);
      expect(find.textContaining('洞察页会据此复盘'), findsOneWidget);
      await tester.tap(find.text('#工作'));
      await settle(tester);
      expect(find.text('补充：标签（已选 1）'), findsOneWidget);
    });

    testWidgets('保存后弹窗选「不用了，返回」不写入心语池', (tester) async {
      final state = _QuoteFakeState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: EditorPage()),
        ),
      );
      await settle(tester);
      await tester.enterText(
        find.byType(TextField).first,
        '今天给自己煮了一杯热茶。慢慢坐下来，心里松了一点。',
      );
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 1000));
      await settle(tester);
      await tester.tap(find.text('保存'));
      await settle(tester);
      expect(find.text('给未来的自己留一句？'), findsOneWidget);
      await tester.tap(find.text('不用了，返回'));
      await settle(tester);
      expect(state.savedQuotes, isEmpty);
    });
  });

  group('V3.7 月历口径', () {
    testWidgets('未记录为浅灰、有记录按心情着色，说明写明多篇取平均',
        (tester) async {
      final now = DateTime.now();
      final diaries = [
        _diary(id: 'c1', content: '今天很平静', moodScore: 4, createdAt: now),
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
      expect(find.textContaining('当天多篇取平均'), findsOneWidget);
      final cells = find.byType(AnimatedContainer);
      final recorded = cells.evaluate().map((e) {
        final box = (e.widget as AnimatedContainer).decoration as BoxDecoration?;
        return box?.color;
      }).toList();
      expect(recorded, contains(XgTheme.moodColor(4).withValues(alpha: 0.38)));
      expect(recorded, contains(XgTheme.unrecordedBg));
    });
  });

  group('V3.7 分组折叠与周报口径', () {
    testWidgets('时间轴按天折叠，默认展开最近一天，点标题展开更早一天',
        (tester) async {
      final now = DateTime.now();
      final diaries = [
        _diary(id: 'd1', content: '今天的记录 AAA', moodScore: 4, createdAt: now),
        _diary(
          id: 'd2',
          content: '昨天的记录 BBB',
          moodScore: 2,
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        _diary(
          id: 'd3',
          content: '前天的记录 CCC',
          moodScore: 3,
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      ];
      final state = _TimelineFakeState(diaries);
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
      await settle(tester);
      expect(find.text('今天的记录 AAA'), findsOneWidget);
      expect(find.text('昨天的记录 BBB'), findsNothing);
      expect(find.text('前天的记录 CCC'), findsNothing);
      await tester.scrollUntilVisible(
        find.textContaining('昨天 ·'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      await tester.tap(find.textContaining('昨天 ·'));
      await settle(tester);
      expect(find.text('昨天的记录 BBB'), findsOneWidget);
      expect(find.text('前天的记录 CCC'), findsNothing);
    });

    testWidgets('洞察页周报写明本周日期区间，设置页无电池优化按钮', (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: InsightsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('本周指周一至周日'), findsOneWidget);
      expect(find.text('按周回看'), findsOneWidget);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: SettingsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('关闭电池优化'), findsNothing);
      expect(find.text('电池优化白名单'), findsNothing);
      await tester.tap(find.text('提醒与小组件'));
      await tester.pumpAndSettle();
      expect(find.text('提醒状态自检'), findsOneWidget);
      expect(find.textContaining('允许两三句后台运行'), findsOneWidget);
    });
  });
}
