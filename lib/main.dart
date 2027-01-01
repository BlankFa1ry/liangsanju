import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants.dart';
import 'core/motion.dart';
import 'core/theme.dart';
import 'data/locale_service.dart';
import 'data/secure_config.dart';
import 'presentation/app_shell.dart';
import 'presentation/pages/privacy_page.dart';
import 'presentation/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 必须初始化中文日期数据，否则 DateFormat(..., 'zh_CN') 会在构建期抛
  // LocaleDataException，release 包表现为时间轴整页灰色错误屏。
  await initializeDateFormatting('zh_CN', null);
  final accepted = await SecureConfig.instance.isPrivacyAccepted();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..initialize(),
      child: XingGuangApp(showPrivacy: !accepted),
    ),
  );
}

class XingGuangApp extends StatelessWidget {
  final bool showPrivacy;

  const XingGuangApp({super.key, required this.showPrivacy});

  @override
  Widget build(BuildContext context) {
    final locale = context.select<AppState, Locale>((s) => s.locale);
    // V3.8.2：监听 themeKey，切换配色后整应用立即重建。
    context.select<AppState, String>((s) => s.themeKey);
    return MaterialApp(
      title: XgConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: XgTheme.light,
      scrollBehavior: const XgScrollBehavior(),
      locale: locale,
      supportedLocales: LocaleService.supported,
      // 必须注册中文 Material/Widgets/Cupertino 本地化委托：
      // 仅设置 locale 与 supportedLocales 时，默认委托只支持英文，
      // AppBar 等控件会抛 No MaterialLocalizations found，整页灰屏。
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: showPrivacy ? const PrivacyPage() : const AppShell(),
    );
  }
}
