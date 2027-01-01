import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/insights_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/doctor_page.dart';
import 'package:xinguang_app/presentation/widgets/today_card.dart';

class _FakeState extends AppState {
  final List<Diary> _items;
  final int _streak;

  // ignore: prefer_initializing_formals
  _FakeState(this._items, {int streak = 0}) : _streak = streak {
    loading = false;
  }

  @override
  List<Diary> get diaries => _items;

  @override
  int get streakDays => _streak;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => XgTheme.apply(XgTheme.defaultKey));

  group('V1.1.1 主题整套换肤', () {
    test('暖杏日与暮蓝雾会同时改变背景晨雾、光晕、主卡渐变和主按钮渐变', () {
      XgTheme.apply('sage');
      final sageBackdrop = List<Color>.from(XgTheme.backdropColors);
      final sageMint = XgTheme.haloMint;
      final sageHero = List<Color>.from(XgTheme.heroGradient);
      final sageButton = List<Color>.from(XgTheme.primaryGradient);

      XgTheme.apply('apricot');
      expect(XgTheme.backdropColors, isNot(equals(sageBackdrop)));
      expect(XgTheme.backdropColors.first, const Color(0xFFFBE3D3));
      expect(XgTheme.haloMint, isNot(sageMint));
      expect(XgTheme.heroGradient, isNot(equals(sageHero)));
      expect(XgTheme.primaryGradient, isNot(equals(sageButton)));
      expect(XgTheme.tileMintBg, isNot(const Color(0xFFD6F2E9)));
      expect(XgTheme.sheetBg, isNot(const Color(0xDCF4FCF9)));

      XgTheme.apply('mist');
      expect(XgTheme.backdropColors.first, const Color(0xFFD6E7F6));
      expect(XgTheme.haloMint, const Color(0x9474B8F0));

      XgTheme.apply('night');
      expect(XgTheme.isDark, isTrue);
      expect(XgTheme.backdropColors.length, 4);
    });
  });

  group('V1.1.1 今日卡与去白闪', () {
    testWidgets('今日卡不再使用实时 BackdropFilter；已记状态不放重复跳转按钮', (tester) async {
      final now = DateTime.now();
      final state = _FakeState([
        Diary(
          id: 'd1',
          content: '今天有点累，但把事做完了。',
          moodScore: 3,
          tags: const ['工作'],
          emotions: const ['fatigue'],
          createdAt: now.millisecondsSinceEpoch,
          updatedAt: now.millisecondsSinceEpoch,
        ),
      ], streak: 2);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: const TodayCard()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('打开今天的记录'), findsNothing);
      expect(find.byKey(const ValueKey<String>('today-view-btn')), findsNothing);
      expect(find.byKey(const ValueKey<String>('today-write-btn')), findsNothing);
      expect(find.text('再记一条'), findsNothing);
      expect(find.byKey(const ValueKey<String>('today-again-btn')), findsNothing);
    });
  });

  group('V1.1.1 洞察页新顺序', () {
    testWidgets('一分钟小课置顶，再到这一阶段的你、场景与情绪、每周回顾', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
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
          child: MaterialApp(theme: XgTheme.light, home: const InsightsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('一分钟小课'), findsOneWidget);
      final lessonY = tester.getCenter(find.text('一分钟小课')).dy;
      final phaseY = tester.getCenter(find.text('这一阶段的你')).dy;
      final coY = tester.getCenter(find.text('读懂自己 · 场景与情绪')).dy;
      final weeklyY = tester.getCenter(find.text('情绪周报')).dy;
      expect(lessonY, lessThan(phaseY));
      expect(phaseY, lessThan(coY));
      expect(coY, lessThan(weeklyY));

      await tester.tap(find.text('一分钟小课'));
      await tester.pumpAndSettle();
      expect(find.text('一分钟了解自己的情绪'), findsOneWidget);
      expect(find.textContaining('1 / 4'), findsOneWidget);
    });
  });

  group('V1.1.1 求助一页纸', () {
    testWidgets('预览页使用晨雾底与冷白纸面，不再出现米黄长条', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const DoctorOnePagePreviewPage(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('给医生看的一页纸'), findsWidgets);
      expect(XgTheme.paperBg, const Color(0xFFF7FCFA));
    });
  });
}
