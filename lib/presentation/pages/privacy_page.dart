import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../data/secure_config.dart';
import '../app_shell.dart';

/// 首次启动隐私说明：明确本地优先与 AI 上传边界。
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: XgTheme.primarySoft,
                  borderRadius: BorderRadius.circular(XgTheme.radiusCard),
                ),
                child: Icon(Icons.auto_awesome,
                    size: 32, color: XgTheme.primary),
              ),
              const SizedBox(height: 24),
              Text(
                '欢迎来到两三句',
                style: TextStyle(
                  fontSize: XgTheme.fontBigNumber,
                  fontWeight: FontWeight.w700,
                  color: XgTheme.textMain,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '一个只属于你的情绪角落。在开始之前，请先了解我们如何对待你的文字：',
                style: TextStyle(fontSize: XgTheme.fontBody, height: 1.7, color: XgTheme.textSub),
              ),
              const SizedBox(height: 28),
              _Item(
                icon: Icons.lock_outline,
                title: '默认只存在本机',
                body: '日记与情绪记录保存在设备本地数据库，无账号、无云端、无默认上传。',
              ),
              _Item(
                icon: Icons.tune,
                title: 'AI 由你自己配置',
                body: '如需情绪解读，请在「设置」中填写你自己的 API 地址与密钥；'
                    '只有主动触发分析时，所选日记才会发送到该接口。',
              ),
              _Item(
                icon: Icons.favorite_border,
                title: '陪伴，而非诊断',
                body: XgConstants.disclaimer,
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    await SecureConfig.instance.acceptPrivacy();
                    if (!context.mounted) return;
                    Navigator.of(context).pushReplacement(
                      XgPageRoute(
                        builder: (_) => const AppShell(),
                      ),
                    );
                  },
                  child: const Text('我已知晓，开始记录'),
                ),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _Item({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: XgTheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: XgTheme.fontSectionTitle,
                    fontWeight: FontWeight.w600,
                    color: XgTheme.textMain,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: XgTheme.fontBody,
                    height: 1.6,
                    color: XgTheme.textSub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
