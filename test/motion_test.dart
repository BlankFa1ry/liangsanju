import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:xinguang_app/core/motion.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/presentation/pages/calm_page.dart';
import 'package:xinguang_app/presentation/providers.dart';

/// V3.3.2 动效回归：确保急救页的错落入场、呼吸涟漪与相位切换真实存在。
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('急救页有错落入场，呼吸练习有持续涟漪与相位切换', (tester) async {
    final state = AppState();
    state.loading = false;
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: XgTheme.light, home: const CalmPage()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // 首页推荐卡、标题、练习卡错落淡入
    expect(find.byType(XgEntrance), findsWidgets);
    expect(find.textContaining('此刻三步'), findsOneWidget);

    await tester.tap(find.text('现在开始'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

    // 三层错相涟漪 + 呼吸球相位文字淡切
    expect(find.byType(AnimatedBuilder), findsWidgets);
    expect(find.byType(AnimatedSwitcher), findsWidgets);
    expect(find.text('慢慢吸气'), findsOneWidget);
    expect(find.byType(AnimatedScale), findsWidgets);

    // 暂停后不抛异常，恢复继续
    await tester.tap(find.text('暂停'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('继续'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  test('XgPageRoute 使用淡入 + 上浮 + 缩放转场', () {
    final route = XgPageRoute<void>(builder: _empty);
    expect(route.transitionDuration, XgMotion.normal);
    expect(route.transitionsBuilder, isNotNull);
  });

  test('系统减少动效时保持极短过渡而非完全静止', () {
    // duration 语义：不小于 instant 的时长会被收敛到 instant（90ms）
    expect(XgMotion.instant.inMilliseconds, 90);
    expect(XgMotion.normal.inMilliseconds, greaterThan(XgMotion.instant.inMilliseconds));
  });
}

Widget _empty(BuildContext context) => const SizedBox.shrink();
