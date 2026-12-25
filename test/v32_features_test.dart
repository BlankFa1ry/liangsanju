import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:xinguang_app/core/diary_filter.dart';
import 'package:xinguang_app/core/regulation.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/data/quote_favorites.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/calm_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/favorites_sheet.dart';

Diary _diary(String id, String content, {List<String> emotions = const [], List<String> tags = const [], int mood = 3}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return Diary(
    id: id,
    content: content,
    moodScore: mood,
    tags: tags,
    emotions: emotions,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('V3.2 全文检索与组合筛选', () {
    final diaries = [
      _diary('a', '今天开会到很晚，感觉压力很大', emotions: ['stress'], tags: ['工作'], mood: 2),
      _diary('b', '和朋友喝了杯咖啡，很开心', emotions: ['joy'], tags: ['生活'], mood: 5),
      _diary('c', '咖啡凉了，慢慢走回家', emotions: ['calm'], tags: ['生活'], mood: 3),
    ];

    test('按正文子串检索（忽略英文大小写）', () {
      expect(DiaryFilter.apply(diaries, query: '咖啡').map((d) => d.id), ['b', 'c']);
      final english = [_diary('d', 'Morning coffee and a quiet walk')];
      expect(DiaryFilter.apply(english, query: 'COFFEE').map((d) => d.id), ['d']);
    });

    test('按标签与情绪中文名检索', () {
      expect(DiaryFilter.apply(diaries, query: '#工作').isEmpty, isTrue);
      expect(DiaryFilter.apply(diaries, query: '工作').map((d) => d.id), ['a']);
      expect(DiaryFilter.apply(diaries, query: '难过').isEmpty, isTrue);
      expect(DiaryFilter.apply(diaries, query: '压力').map((d) => d.id), ['a']);
    });

    test('检索与打分、标签、情绪条件可叠加', () {
      final result = DiaryFilter.apply(
        diaries,
        query: '咖啡',
        moodScore: 5,
        tag: '生活',
        emotion: 'light',
      );
      expect(result.map((d) => d.id), ['b']);
      expect(DiaryFilter.apply(diaries, query: '咖啡', moodScore: 1).isEmpty, isTrue);
    });

    test('情绪筛选按四个大方向归类，无标签旧日记按坐标兜底', () {
      expect(DiaryFilter.apply(diaries, emotion: 'tense').map((d) => d.id), ['a']);
      expect(DiaryFilter.apply(diaries, emotion: 'light').map((d) => d.id), ['b']);
      expect(DiaryFilter.apply(diaries, emotion: 'slow').map((d) => d.id), ['c']);
      final legacy = _diary('old', '旧日记', mood: 1);
      expect(DiaryFilter.apply([legacy], emotion: 'heavy').map((d) => d.id), ['old']);
    });
  });

  group('V3.2 心语收藏纯逻辑', () {
    test('收藏与取消收藏', () {
      expect(QuoteFavorites.toggleIn(const [], '今天也请温柔地对待自己。'), [
        '今天也请温柔地对待自己。',
      ]);
      expect(
        QuoteFavorites.toggleIn(['A', 'B'], 'A'),
        ['B'],
      );
    });

    test('超过 200 条时移除最早收藏', () {
      final initial = List.generate(200, (i) => '句$i');
      final next = QuoteFavorites.toggleIn(initial, '新句');
      expect(next.length, 200);
      expect(next.first, '句1');
      expect(next.last, '新句');
    });
  });

  group('V3.2 情绪调节模型', () {
    test('按 Russell 四象限推荐不同练习', () {
      expect(RegulationCatalog.recommend(valence: 20, arousal: 80).key, 'breathing478');
      expect(RegulationCatalog.recommend(valence: 20, arousal: 20).key, 'grounding54321');
      expect(RegulationCatalog.recommend(valence: 80, arousal: 80).key, 'breathingBox');
      expect(RegulationCatalog.recommend(valence: 80, arousal: 20).key, 'breathing478');
    });

    test('4-7-8 呼吸时间线阶段正确且能完成', () {
      final p = RegulationCatalog.breathing478;
      expect(p.totalSeconds, 57);
      final s0 = BreathTimeline.at(p, 0);
      expect(s0.phase.key, 'inhale');
      expect(s0.remainingSeconds, 4);
      final s4 = BreathTimeline.at(p, 4);
      expect(s4.phase.key, 'hold');
      expect(s4.remainingSeconds, 7);
      final s11 = BreathTimeline.at(p, 11);
      expect(s11.phase.key, 'exhale');
      expect(s11.remainingSeconds, 8);
      final s19 = BreathTimeline.at(p, 19);
      expect(s19.round, 2);
      expect(s19.phase.key, 'inhale');
      final done = BreathTimeline.at(p, 57);
      expect(done.finished, isTrue);
      expect(done.phaseProgress, 1);
    });
  });

  group('V3.2 页面交互', () {
    testWidgets('情绪急救首页按最近一篇心情推荐并可进入着陆练习', (tester) async {
      final state = AppState();
      state.loading = false;
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const CalmPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('此刻三步'), findsOneWidget);
      expect(find.text('4-7-8 放松呼吸'), findsWidgets);

      await tester.tap(find.text('5-4-3-2-1 感官着陆'));
      await tester.pumpAndSettle();
      expect(find.textContaining('看见 5 样东西'), findsOneWidget);
      expect(find.text('已完成 0 / 5'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.textContaining(['看见 5 样东西', '摸到 4 种触感', '听到 3 种声音', '闻到 2 种气味', '尝到 1 种味道'][i]));
        await tester.pumpAndSettle();
      }
      expect(find.text('已完成 5 / 5'), findsOneWidget);
      expect(find.textContaining('谢谢你花这几分钟'), findsOneWidget);
      expect(find.text('记下此刻'), findsOneWidget);
    });

    testWidgets('呼吸练习按秒推进阶段', (tester) async {
      final state = AppState();
      state.loading = false;
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const CalmPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('现在开始'));
      // 呼吸视图有持续涟漪动效，用固定推进避免 pumpAndSettle 等待无限动画
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('慢慢吸气'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('轻轻屏息'), findsOneWidget);
    });

    testWidgets('心语收藏夹展示空态与收藏条目', (tester) async {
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
      expect(find.text('今天也请温柔地对待自己。'), findsOneWidget);
      expect(find.text('换一句看看'), findsOneWidget);
    });
  });
}
