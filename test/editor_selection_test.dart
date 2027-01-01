import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/editor_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/mood_selector.dart';

/// V3.2.1 回归 + V1.0.1「先写后浮现」：直接驱动完整 EditorPage，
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

  Future<void> writeAndReveal(WidgetTester tester, String text) async {
    await tester.enterText(
      find.byKey(const ValueKey<String>('editor-content')),
      text,
    );
    // 停顿 1.2 秒触发本地分析 → 涟漪浮现（900ms）。
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();
  }

  Future<void> mountEditor(WidgetTester tester, {Diary? diary}) async {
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
          home: EditorPage(diary: diary),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('新建日记：情绪选项默认隐藏，写完分析后才浮现且可逐个点选', (tester) async {
    await mountEditor(tester);

    // 初始只有写作卡：情绪控件与标签都不出现。
    expect(find.text('此刻更像哪一类？'), findsNothing);
    expect(find.text('整体心情'), findsNothing);
    expect(find.textContaining('补充：标签'), findsNothing);
    expect(find.text('写完了'), findsOneWidget);

    await writeAndReveal(tester, '今天有点焦虑，工作压力有点大');
    expect(find.text('今天大概是'), findsOneWidget);
    expect(find.text('此刻更像哪一类？'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);

    // 自动识别会先预选几个词，先清空再逐个点选。
    if (find.text('清空已选').evaluate().isNotEmpty) {
      await tapWord(tester, '清空已选');
    }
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

  testWidgets('编辑预选「难过」的旧日记：情绪区默认收起，点「调整情绪」后可改选', (tester) async {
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
    await mountEditor(tester, diary: diary);

    // 旧日记再打开默认收起，避免一进页面又铺满控件。
    expect(find.textContaining('已选 1 个'), findsNothing);
    expect(find.text('调整情绪'), findsOneWidget);
    await tapWord(tester, '调整情绪');
    expect(find.textContaining('已选 1 个'), findsOneWidget);
    await tapWord(tester, '难过');
    expect(find.textContaining('已选 '), findsNothing);
    await tapWord(tester, '开心');
    expect(find.textContaining('已选 1 个'), findsOneWidget);
  });

  testWidgets('正文识别后仍可继续改选细项词并即时更新坐标', (tester) async {
    await mountEditor(tester);
    await writeAndReveal(tester, '今天心里沉沉的，有点难过');
    expect(
      find.byWidgetPredicate((w) =>
          w is Text &&
          ((w.data ?? '').contains('已选 ') || (w.data ?? '').contains('识别到 '))),
      findsWidgets,
    );

    // 识别之后继续点细项词，不再抛 LateInitializationError
    await tapWord(tester, '清空已选');
    await tapWord(tester, '绷着 / 不舒服');
    await tapWord(tester, '焦虑');
    expect(find.textContaining('已选 1 个：焦虑'), findsOneWidget);
    expect(find.textContaining('系统判断：'), findsOneWidget);
  });

  testWidgets('浮现后整体心情只读且自动判断，位置在情绪选择之上', (tester) async {
    await mountEditor(tester);
    await writeAndReveal(tester, '今天心里沉沉的，有点难过，什么都不想做');

    // 顺序：整体心情 → 情绪选择
    final mood = tester.getCenter(find.text('今天大概是'));
    final picker = tester.getCenter(find.text('此刻更像哪一类？'));
    expect(mood.dy, lessThan(picker.dy));

    // 整体心情只读，点它不会改变档位
    final selector = find.byType(MoodSelector);
    expect(tester.widget<MoodSelector>(selector).readOnly, isTrue);
    final before = tester.widget<MoodSelector>(selector).value;
    await tester.tap(selector);
    await tester.pumpAndSettle();
    expect(tester.widget<MoodSelector>(selector).value, before);
    expect(
      find.byWidgetPredicate((w) =>
          w is Text &&
          ((w.data ?? '').contains('已选 ') || (w.data ?? '').contains('识别到 '))),
      findsWidgets,
    );

    await tapWord(tester, '愉悦');
    await tapWord(tester, '开心');
    expect(find.textContaining('开心'), findsWidgets);
  });

  testWidgets('写完了首次点击先分析并浮现情绪，不直接丢下页面', (tester) async {
    await mountEditor(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('editor-content')),
      '今天心里沉沉的，有点难过',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('editor-finish-btn')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();
    expect(find.byType(EditorPage), findsOneWidget);
    expect(find.text('今天大概是'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);
  });
}
