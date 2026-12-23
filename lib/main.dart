import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants.dart';
import 'core/theme.dart';
import 'data/secure_config.dart';
import 'presentation/app_shell.dart';
import 'presentation/pages/privacy_page.dart';
import 'presentation/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
    return MaterialApp(
      title: XgConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: XgTheme.light,
      home: showPrivacy ? const PrivacyPage() : const AppShell(),
    );
  }
}
