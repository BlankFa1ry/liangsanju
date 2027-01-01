import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import 'settings_detail_page.dart';
import '../widgets/xg_page.dart';

/// 设置首页（V1.0.1）：大标题 + 白色大圆角分组卡，功能分类与原版一致。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const _icons = <IconData>[
    Icons.auto_awesome_outlined,
    Icons.notifications_none_rounded,
    Icons.tune_rounded,
    Icons.shield_outlined,
    Icons.person_outline_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return XgPage(
      title: '设置',
      subtitle: '把两三句调成你舒服的样子',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 136),
        children: [
          XgCard(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < SettingsSection.values.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: XgTheme.divider, indent: 68),
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: XgTheme.chipBg,
                        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                      ),
                      child: Icon(_icons[i], size: 20, color: XgTheme.primary),
                    ),
                    title: Text(
                      SettingsSection.values[i].label,
                      style: TextStyle(
                        fontSize: XgTheme.fontBodyLg,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain,
                      ),
                    ),
                    subtitle: Text(
                      SettingsSection.values[i].subtitle,
                      style: TextStyle(
                        fontSize: XgTheme.fontLabel,
                        color: XgTheme.textSub,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: XgTheme.textSub,
                    ),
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
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '两三句 V1.0.1 · 本地优先 · 无账号无云端 · MIT 开源',
              style: TextStyle(
                fontSize: XgTheme.fontLabel,
                height: 1.7,
                color: XgTheme.textSub,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
