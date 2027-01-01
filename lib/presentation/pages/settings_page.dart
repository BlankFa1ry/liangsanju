import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import 'settings_detail_page.dart';

/// V3.8.1 设置首页：从一整页长表单收敛为 5 个分类入口，点进二级页操作。
/// 保留原有全部功能，并新增「个性化」「关于我」。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const _icons = <IconData>[
    Icons.auto_awesome_outlined,
    Icons.notifications_active_outlined,
    Icons.tune_outlined,
    Icons.shield_outlined,
    Icons.person_outline,
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: Text(
            '把设置按用途收好，点进分类即可调整。',
            style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < SettingsSection.values.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, color: XgTheme.divider, indent: 56),
                ListTile(
                  leading: Icon(_icons[i], color: XgTheme.primary),
                  title: Text(SettingsSection.values[i].label),
                  subtitle: Text(
                    SettingsSection.values[i].subtitle,
                    style: const TextStyle(fontSize: XgTheme.fontLabel),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push<void>(
                    context,
                    XgPageRoute(
                      builder: (_) => SettingsDetailPage(
                        section: SettingsSection.values[i],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '两三句 V1.0.0 · 本地优先 · 无账号无云端 · MIT 开源',
            style: TextStyle(fontSize: XgTheme.fontLabel, height: 1.7, color: XgTheme.textSub),
          ),
        ),
      ],
    );
  }
}
