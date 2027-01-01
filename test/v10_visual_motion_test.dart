import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xinguang_app/core/motion.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/quick_note_sheet.dart';
import 'package:xinguang_app/presentation/widgets/today_card.dart';
import 'package:xinguang_app/presentation/widgets/xg_button.dart';

class _FakeState extends AppState {
  final List<Diary> _items;
  final int _streak;
  // 参数名沿用可读的 streak，不改私有字段名。
  // ignore: prefer_initializing_formals
  _FakeState(this._items, {int streak = 0}) : _streak = streak {
    loading = false;
  }

  @override
  List<Diary> get diaries => _items;

  @override
  int get streakDays => _streak;
}

Diary _diary({
  String id = 'd1',
  int mood = 4,
  required DateTime createdAt,
  String content = '今天还不错',
}) =>
    Diary(
      id: id,
      content: content,
      moodScore: mood,
      tags: const [],
      emotions: const ['joy'],
      createdAt: createdAt.millisecondsSinceEpoch,
      updatedAt: createdAt.millisecondsSinceEpoch,
    );

double _contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) =>
        v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final la = lum(a), lb = lum(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  tearDown(() => XgTheme.apply(XgTheme.defaultKey));

  group('V1.0 动效地基：弹簧 / 减少动效 / 按钮', () {
    test('XgSpring 三档弹簧最终都收敛到目标值', () {
      for (final spring in [XgSpring.snap, XgSpring.soft, XgSpring.bouncy]) {
        final sim = XgSpring.settle(spring: spring, from: 1, to: 0);
        expect(sim.isDone(2.0), isTrue);
        expect(sim.x(2.0).abs(), lessThan(0.05));
      }
    });

    testWidgets('减少动效：时长收敛到 90ms 以内且 reduced 为 true', (tester) async {
      late bool reduced;
      late Duration d;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = XgMotion.reduced(context);
              d = XgMotion.duration(context, XgMotion.slow);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(reduced, isTrue);
      expect(d, lessThanOrEqualTo(XgMotion.instant));
    });

    testWidgets('XgButton 三种变体都能渲染并响应点击', (tester) async {
      final taps = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: Column(
              children: [
                XgButton(label: '主按钮', onPressed: () => taps.add('p')),
                XgButton(
                  label: '次按钮',
                  variant: XgButtonVariant.tonal,
                  onPressed: () => taps.add('t'),
                ),
                XgButton(
                  label: '幽灵按钮',
                  variant: XgButtonVariant.ghost,
                  onPressed: () => taps.add('g'),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('主按钮'), findsOneWidget);
      expect(find.text('次按钮'), findsOneWidget);
      expect(find.text('幽灵按钮'), findsOneWidget);
      await tester.tap(find.text('主按钮'));
      await tester.tap(find.text('次按钮'));
      await tester.tap(find.text('幽灵按钮'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(taps, ['p', 't', 'g']);
    });
  });

  group('V1.0 今日卡三态', () {
    Future<void> pumpCard(WidgetTester tester, _FakeState state) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const TodayCard()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
    }

    testWidgets('状态 A：今天未记 → 呼吸星 + 写两三句', (tester) async {
      final state = _FakeState(const []);
      addTearDown(state.dispose);
      await pumpCard(tester, state);
      expect(find.byKey(const ValueKey<String>('today-write-btn')), findsOneWidget);
      expect(find.text('写两三句'), findsOneWidget);
      expect(find.textContaining('今天'), findsWidgets);
    });

    testWidgets('状态 B：今天已记且连续 → 情绪词 + 连续天数，卡片内不再放跳转按钮', (tester) async {
      final now = DateTime.now();
      final state = _FakeState([_diary(createdAt: now)], streak: 3);
      addTearDown(state.dispose);
      await pumpCard(tester, state);
      expect(find.byKey(const ValueKey<String>('today-view-btn')), findsNothing);
      expect(find.text('打开今天的记录'), findsNothing);
      expect(find.byKey(const ValueKey<String>('today-write-btn')), findsNothing);
      expect(find.byKey(const ValueKey<String>('today-again-btn')), findsNothing);
      expect(find.text('再记一条'), findsNothing);
      expect(find.textContaining('已连续 3 天'), findsOneWidget);
    });

    testWidgets('状态 C：今天已记但断了连续 → 回来就好，不罚断签', (tester) async {
      final now = DateTime.now();
      final state = _FakeState([_diary(createdAt: now)], streak: 0);
      addTearDown(state.dispose);
      await pumpCard(tester, state);
      expect(find.text('回来就好，今天重新开始'), findsOneWidget);
      expect(find.textContaining('断签'), findsNothing);
    });
  });

  group('V1.0 里程碑只弹一次', () {
    testWidgets('第 7 天首次弹出、次日不再弹', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime.now();
      final state = _FakeState([_diary(createdAt: now)], streak: 7);
      addTearDown(state.dispose);
      final saved = _diary(createdAt: now, content: '今天来过了');
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Builder(builder: (c) {
            ctx = c;
            return const Scaffold(body: SizedBox.shrink());
          }),
        ),
      );
      final first = maybeShowMilestone(ctx, state, saved: saved);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('第 7 天'), findsOneWidget);
      await tester.tap(find.text('收下'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));
      await first;
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('第 7 天'), findsNothing);

      await maybeShowMilestone(ctx, state, saved: saved);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('第 7 天'), findsNothing);
    });
  });

  group('V1.0 金色 token 对比度', () {
    test('四套主题：金色图形 ≥3:1、金色文字 ≥4.5:1', () {
      for (final preset in XgTheme.presets) {
        XgTheme.apply(preset.key);
        expect(
          _contrast(XgTheme.accentGold, XgTheme.background),
          greaterThanOrEqualTo(3.0),
          reason: '${preset.key} accentGold 对比度不足',
        );
        expect(
          _contrast(XgTheme.accentGoldText, XgTheme.background),
          greaterThanOrEqualTo(4.5),
          reason: '${preset.key} accentGoldText 对比度不足',
        );
      }
    });
  });
}
