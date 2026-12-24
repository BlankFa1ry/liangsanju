import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/mood_selector.dart';

/// V3.2.1 回归：直接驱动完整 EditorPage，且不做 warnIfMissed 豁免，
/// 用真实 hit-test 还原真机「手指点具体感受」的链路。
void main() {
  Future<void> tapWord(WidgetTester tester, String label) async {
    final finder = find.text(label);
    expect(finder, findsOneWidget, reason: '应能找到词：$label');
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder); // 严格命中：若被遮挡会直接失败
    await tester.pumpAndSettle();
  }

  testWidgets('新建日记：逐个点细项词能选中、取消与累积', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: AppState(),
        child: MaterialApp(
          theme: XgTheme.light,
          home: const EditorPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tapWord(tester, '焦虑');
    expect(find.textContaining('已选 1 个'), findsOneWidget);
    await tapWord(tester, '压力');
    expect(find.textContaining('已选 2 个'), findsOneWidget);
    await tapWord(tester, '难过');
    expect(find.textContaining('已选 3 个'), findsOneWidget);
    // 再点一次「焦虑」应取消
    await tapWord(tester, '焦虑');
    expect(find.textContaining('已选 2 个'), findsOneWidget);
    await tapWord(tester, '清空已选');
    expect(find.textContaining('已选 '), findsNothing);
  });

  testWidgets('编辑预选「难过」的旧日记：可取消并改选其他词', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime.now().millisecondsSinceEpoch;
    final diary = Diary(
      id: 'old-1',
      content: '今天有点闷',
      moodScore: 2,
      tags: const [],
      emotions: const ['sadness'],
      valence: 20,
      arousal: 30,
      createdAt: now,
      updatedAt: now,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: AppState(),
        child: MaterialApp(
          theme: XgTheme.light,
          home: EditorPage(diary: diary),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('已选 1 个'), findsOneWidget);
    await tapWord(tester, '难过');
    expect(find.textContaining('已选 '), findsNothing);
    await tapWord(tester, '开心');
    expect(find.textContaining('已选 1 个'), findsOneWidget);
  });

  testWidgets('正文识别后仍可继续改选细项词并即时更新坐标', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: AppState(),
        child: MaterialApp(
          theme: XgTheme.light,
          home: const EditorPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '今天心里沉沉的，有点难过');
    await tester.pumpAndSettle();
    await tapWord(tester, '按正文识别');
    expect(find.textContaining('已选 '), findsWidgets);

    // 识别之后继续点细项词，不再抛 LateInitializationError
    await tapWord(tester, '清空已选');
    await tapWord(tester, '绷着 / 不舒服');
    await tapWord(tester, '焦虑');
    expect(find.textContaining('已选 1 个：焦虑'), findsOneWidget);
    expect(find.textContaining('系统判断：'), findsOneWidget);
  });

  testWidgets('按正文识别在框下最上面，整体心情只读且自动判断', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: AppState(),
        child: MaterialApp(
          theme: XgTheme.light,
          home: const EditorPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 顺序：按正文识别 → 整体心情 → 情绪选择
    final detect = tester.getCenter(find.text('按正文识别'));
    final mood = tester.getCenter(find.text('整体心情'));
    final picker = tester.getCenter(find.text('此刻更像哪一类？'));
    expect(detect.dy, lessThan(mood.dy));
    expect(mood.dy, lessThan(picker.dy));

    // 整体心情只读，点它不会改变档位
    final selector = find.byType(MoodSelector);
    expect(tester.widget<MoodSelector>(selector).readOnly, isTrue);
    final before = tester.widget<MoodSelector>(selector).value;
    await tester.tap(selector);
    await tester.pumpAndSettle();
    expect(tester.widget<MoodSelector>(selector).value, before);

    // 点识别后由正文自动写入情绪与整体心情
    await tester.enterText(
        find.byType(TextField).first, '今天心里沉沉的，有点难过，什么都不想做');
    await tester.pumpAndSettle();
    await tapWord(tester, '按正文识别');
    expect(find.textContaining('已选 '), findsWidgets);

    await tapWord(tester, '愉悦');
    await tapWord(tester, '开心');
    expect(find.textContaining('开心'), findsWidgets);
  });
}
