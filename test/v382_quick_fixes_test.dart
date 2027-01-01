import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/settings_detail_page.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/analyze_dialog.dart';

Diary _diary({
  required String id,
  required String content,
  int moodScore = 3,
  DateTime? createdAt,
}) {
  final now = (createdAt ?? DateTime.now()).millisecondsSinceEpoch;
  return Diary(
    id: id,
    content: content,
    moodScore: moodScore,
    tags: const [],
    createdAt: now,
    updatedAt: now,
  );
}

AiAnalysis _analysis(String diaryId) => AiAnalysis(
      id: 'a1',
      diaryId: diaryId,
      source: 'ai',
      provider: 'test',
      model: 'test-model',
      emotionLabel: '开心',
      emotions: const ['joy'],
      valence: 85,
      arousal: 70,
      intensity: 80,
      empathyText: '这份亮色值得被好好收下。',
      suggestionText: '慢慢品味这一刻。',
      riskFlag: 0,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

void main() {
  tearDown(() {
    XgTheme.apply(XgTheme.defaultKey);
  });

  group('V3.8.2 解读详情 / 整体心情数量 / 关于我 / 颜色主题', () {
    testWidgets('解读详情只展示解读本身，不贴日记原文', (tester) async {
      final state = _FakeState(diaries: const []);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const SizedBox()),
        ),
      );
      // 不 await：showDialog 的 Future 只有在关闭弹层后才会完成。
      showAnalysisDetailDialog(
        tester.element(find.byType(SizedBox)),
        _analysis('d1'),
      );
      await tester.pumpAndSettle();

      expect(find.text('情绪回响'), findsOneWidget);
      expect(find.text('这份亮色值得被好好收下。'), findsOneWidget);
      expect(find.text('这是一段绝不该出现在解读弹层里的私密日记原文'), findsNothing);
      expect(find.textContaining('原文'), findsNothing);
      await tester.tap(find.text('收下'));
      await tester.pumpAndSettle();
    });

    testWidgets('心光整体心情筛选：颜色点改为该档位已有篇数', (tester) async {
      final state = _FakeState(
        diaries: [
          _diary(id: '1', content: '低落一', moodScore: 1),
          _diary(id: '2', content: '低落二', moodScore: 1),
          _diary(id: '3', content: '平静一', moodScore: 3),
        ],
      );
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
      await tester.tap(find.byKey(const ValueKey<String>('xg-search-btn')));
      await tester.pumpAndSettle();

      final row = find.ancestor(
        of: find.text('低落'),
        matching: find.byType(Row),
      );
      expect(find.descendant(of: row, matching: find.text('2')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('1')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('3')), findsOneWidget);
      final allRow = find.ancestor(
        of: find.text('全部'),
        matching: find.byType(Row),
      );
      expect(find.descendant(of: allRow, matching: find.text('3')), findsOneWidget);
    });

    testWidgets('关于我：覆盖天数按去重日期计算，并展示打赏入口', (tester) async {
      final d1 = DateTime(2026, 12, 28, 9);
      final d2 = DateTime(2026, 12, 28, 21);
      final d3 = DateTime(2026, 12, 30, 10);
      final state = _FakeState(
        diaries: [
          _diary(id: '1', content: '一', createdAt: d1),
          _diary(id: '2', content: '二', createdAt: d2),
          _diary(id: '3', content: '三', createdAt: d3),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const SettingsDetailPage(section: SettingsSection.about),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('覆盖 2 天'), findsOneWidget);
      expect(find.textContaining('{2026'), findsNothing);
      expect(find.text('覆盖天数'), findsOneWidget);
      expect(find.text('支持两三句'), findsOneWidget);
      expect(find.text('微信赞赏'), findsOneWidget);
      expect(find.text('支付宝赞助'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(2));
    });

    test('颜色主题预设包含 4 套且切换生效，未知键回落默认', () {
      expect(XgTheme.presets.length, greaterThanOrEqualTo(4));
      final keys = XgTheme.presets.map((p) => p.key).toSet();
      expect(keys, containsAll(['sage', 'apricot', 'mist', 'night']));

      expect(XgTheme.apply('night'), isTrue);
      expect(XgTheme.current.key, 'night');
      expect(XgTheme.light.brightness, Brightness.dark);
      expect(XgTheme.primary, XgTheme.presetOf('night').primary);

      expect(XgTheme.apply('not-exist'), isFalse);
      expect(XgTheme.current.key, XgTheme.defaultKey);
    });

    testWidgets('个性化页可点选颜色主题并切换', (tester) async {
      final state = _FakeState(diaries: const []);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const SettingsDetailPage(
                section: SettingsSection.personalization),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('颜色主题'), findsOneWidget);
      for (final preset in XgTheme.presets) {
        expect(find.text(preset.label), findsOneWidget);
      }
      expect(find.text('暖杏日'), findsOneWidget);
      await tester.tap(find.text('暖杏日'));
      await tester.pumpAndSettle();
      expect(state.themeKey, 'apricot');
      expect(XgTheme.current.key, 'apricot');
    });
  });
}

class _FakeState extends AppState {
  final List<Diary> _fakeDiaries;
  final Map<String, List<AiAnalysis>> _fakeHistory;
  String _theme;

  _FakeState({
    required List<Diary> diaries,
    Map<String, List<AiAnalysis>> history = const {},
  })  : _fakeDiaries = diaries,
        _fakeHistory = history,
        _theme = XgTheme.defaultKey {
    loading = false;
  }

  @override
  List<Diary> get diaries => _fakeDiaries;

  @override
  List<Diary> get filteredDiaries => _fakeDiaries;

  @override
  List<AiAnalysis> get analyses => _fakeHistory.values
      .map((l) => l.isEmpty ? null : l.first)
      .whereType<AiAnalysis>()
      .toList();

  @override
  AiAnalysis? analysisFor(String diaryId) {
    final l = _fakeHistory[diaryId];
    return (l == null || l.isEmpty) ? null : l.first;
  }

  @override
  List<AiAnalysis> analysisHistoryFor(String diaryId) =>
      _fakeHistory[diaryId] ?? const [];

  @override
  String get themeKey => _theme;

  @override
  Future<void> setTheme(String key) async {
    XgTheme.apply(key);
    _theme = XgTheme.current.key;
    notifyListeners();
  }
}
