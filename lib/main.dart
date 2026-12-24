import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants.dart';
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
    return MaterialApp(
      title: XgConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: XgTheme.light,
      locale: locale,
      supportedLocales: LocaleService.supported,
      home: showPrivacy ? const PrivacyPage() : const AppShell(),
    );
  }
}
