import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xinguang_app/core/quote_selector.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/data/affirmation_service.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/widgets/today_card.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/favorites_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('V3.4 从笔记抽句与轮换纯逻辑', () {
    test('按句末标点提取 4~40 字候选句并去重', () {
      final candidates = QuoteSelector.extractCandidates(
        '今天下班很早。路上买了花！回家慢慢煮了茶。\n今天下班很早，心情不错。',
      );
      expect(candidates, [
        '今天下班很早',
        '路上买了花',
        '回家慢慢煮了茶',
        '今天下班很早，心情不错',
      ]);
      expect(QuoteSelector.extractCandidates('短'), isEmpty);
      expect(QuoteSelector.extractCandidates(' '), isEmpty);
      final long = '这是一个超过四十个字的很长很长的句子用来验证超长正文兜底截断逻辑是否稳定可靠不会抛异常啊';
      expect(QuoteSelector.extractCandidates(long).single.length,
          QuoteSelector.maxLength);
    });

    test('每日选句确定性，自有心语按每 3 天出现一次', () {
      const base = ['内置句A', '内置句B', '内置句C'];
      const own = ['给自己的一句话'];
      final d0 = QuoteSelector.daily(dayIndex: 0, basePool: base, personalQuotes: own);
      final d1 = QuoteSelector.daily(dayIndex: 1, basePool: base, personalQuotes: own);
      final d3 = QuoteSelector.daily(dayIndex: 3, basePool: base, personalQuotes: own);
      expect(d0, '给自己的一句话');
      expect(d1, '内置句B');
      expect(d3, own.first);
      expect(QuoteSelector.daily(dayIndex: 0, basePool: base, personalQuotes: own,
          pinnedQuote: '固定句'), '固定句');
      expect(QuoteSelector.daily(dayIndex: 0, basePool: base,
          pinnedQuote: '固定句'), '固定句');
    });

    test('换一句排除当前句，有自有心语时可能被抽中', () {
      const base = ['A', 'B', 'C', 'D'];
      for (var i = 0; i < 30; i++) {
        expect(QuoteSelector.next(basePool: base, current: 'A'), isNot('A'));
      }
      final picked = <String>{};
      for (var i = 0; i < 60; i++) {
        picked.add(QuoteSelector.next(
          basePool: base,
          personalQuotes: const ['我的话'],
          current: 'A',
        ));
      }
      expect(picked.contains('我的话'), isTrue);
      expect(picked.contains('A'), isFalse);
    });

    test('AffirmationService 固定句支持自有心语', () async {
      await AffirmationService.init();
      await AffirmationService.setPersonalQuotes(const ['我可以慢慢来']);
      expect(await AffirmationService.pinQuote('我可以慢慢来'), '我可以慢慢来');
      expect(AffirmationService.pinnedQuote, '我可以慢慢来');
      await AffirmationService.pinQuote(null);
      expect(AffirmationService.pinnedQuote, isNull);
    });
  });

  group('V3.4 笔记设为心语交互', () {
    testWidgets('日记菜单「设为我的心语」可打开候选句弹层', (tester) async {
      final state = _FakeAppState([
        Diary(
          id: 'd-v34',
          content: '今天慢慢走回家。给自己煮了一杯热茶。',
          moodScore: 4,
          tags: const [],
          emotions: const ['calm'],
          createdAt: DateTime.now().millisecondsSinceEpoch,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      ]);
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
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await tester.pumpAndSettle();
      expect(find.text('设为我的心语'), findsOneWidget);
      await tester.tap(find.text('设为我的心语'));
      await tester.pumpAndSettle();
      expect(find.text('把这句话留给自己'), findsOneWidget);
      expect(find.text('今天慢慢走回家'), findsWidgets);
      expect(find.text('给自己煮了一杯热茶'), findsOneWidget);
      expect(find.text('存为我的心语'), findsOneWidget);
      await tester.tap(find.text('给自己煮了一杯热茶'));
      await tester.pumpAndSettle();
      expect(find.text('取消心语'), findsNothing);
    });

    testWidgets('收藏夹展示自有心语分区与桌面组件说明', (tester) async {
      final state = AppState();
      state.loading = false;
      state.favoriteQuotes = const ['今天也请温柔地对待自己。'];
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: Scaffold(body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showFavoritesSheet(context),
                child: const Text('打开'),
              ),
            )),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      expect(find.text('心语收藏夹 · 1'), findsOneWidget);
      expect(find.textContaining('桌面 4×1 组件每天独立随机换一句'), findsOneWidget);
      expect(find.text('换一句看看'), findsOneWidget);
    });

    testWidgets('时间轴空态可渲染且今日心语卡正常', (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: Scaffold(body: TimelinePage())),
        ),
      );
      // 今日卡星标呼吸动画持续运行，不能用 pumpAndSettle，改为有限时长推进。
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(TodayCard), findsOneWidget);
      expect(find.text(state.todayQuote), findsWidgets);
      expect(find.textContaining('还没写下第一篇'), findsOneWidget);
    });
  });
}

/// PC 端无 sqflite 实现，用内存日记替身验证真实时间轴菜单交互。
class _FakeAppState extends AppState {
  final List<Diary> _fakeDiaries;
  _FakeAppState(this._fakeDiaries) {
    loading = false;
  }

  @override
  List<Diary> get diaries => _fakeDiaries;

  @override
  List<Diary> get filteredDiaries => _fakeDiaries;
}
