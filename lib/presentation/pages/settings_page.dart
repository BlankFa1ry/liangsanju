import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import 'settings_detail_page.dart';
import '../widgets/xg_page.dart';

/// 设置首页（V1.0.2）：把 5 个分类做成大面积卡片，撑满页面、一眼可点。
/// - 「AI 与智能」作为通栏主卡；
/// - 其余 4 项 2×2 大卡排列，图标、标题、说明都有足够留白；
/// - 每个分类的文案与进入的二级页保持原样，不改内部功能。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const _icons = <IconData>[
    Icons.auto_awesome_outlined,
    Icons.notifications_none_rounded,
    Icons.tune_rounded,
    Icons.shield_outlined,
    Icons.person_outline_rounded,
  ];

  void _open(BuildContext context, SettingsSection section) {
    Navigator.push<void>(
      context,
      XgPageRoute(builder: (_) => SettingsDetailPage(section: section)),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final sections = SettingsSection.values;
    return XgPage(
      title: '设置',
      subtitle: '把两三句调成你舒服的样子',
      child: ListView(
        physics: XgMotion.listPhysics,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 136),
        children: [
          XgEntrance(
            order: 0,
            child: XgCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
            hero: true,
            onTap: () => _open(context, sections[0]),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: XgTheme.tileMintBg,
                    borderRadius: BorderRadius.circular(XgTheme.radiusButton),
                  ),
                  child: Icon(_icons[0], size: 26, color: XgTheme.tileMintFg),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sections[0].label,
                        style: TextStyle(
                          fontSize: XgTheme.fontBodyLg,
                          fontWeight: FontWeight.w700,
                          color: XgTheme.textMain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sections[0].subtitle,
                        style: TextStyle(
                          fontSize: XgTheme.fontLabel,
                          height: 1.4,
                          color: XgTheme.textSub,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded,
                    size: 20, color: XgTheme.primary),
              ],
            ),
          ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: XgEntrance(
                      order: 1,
                      child: _buildTile(context, sections[1], _icons[1]))),
              const SizedBox(width: 12),
              Expanded(
                  child: XgEntrance(
                      order: 2,
                      child: _buildTile(context, sections[2], _icons[2]))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: XgEntrance(
                      order: 3,
                      child: _buildTile(context, sections[3], _icons[3]))),
              const SizedBox(width: 12),
              Expanded(
                  child: XgEntrance(
                      order: 4,
                      child: _buildTile(context, sections[4], _icons[4]))),
            ],
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              '两三句 V1.1.1 · 本地优先 · 无账号无云端 · MIT 开源',
              style: TextStyle(
                fontSize: XgTheme.fontLabel,
                height: 1.6,
                color: XgTheme.textSub,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(BuildContext context, SettingsSection section, IconData icon) {
    final index = section.index;
    final bg = switch (index) {
      1 => XgTheme.tileLemonBg,
      2 => XgTheme.tilePeachBg,
      3 => XgTheme.tileSkyBg,
      _ => XgTheme.tileLilacBg,
    };
    final fg = switch (index) {
      1 => XgTheme.tileLemonFg,
      2 => XgTheme.tilePeachFg,
      3 => XgTheme.tileSkyFg,
      _ => XgTheme.tileLilacFg,
    };
    return XgCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      onTap: () => _open(context, section),
      child: SizedBox(
        height: 136,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                  ),
                  child: Icon(icon, size: 22, color: fg),
                ),
                const Spacer(),
                Icon(Icons.chevron_right_rounded,
                    size: 22, color: XgTheme.textSub),
              ],
            ),
            const Spacer(),
            Text(
              section.label,
              style: TextStyle(
                fontSize: XgTheme.fontBodyLg,
                fontWeight: FontWeight.w700,
                color: XgTheme.textMain,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              section.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: XgTheme.fontLabel,
                height: 1.4,
                color: XgTheme.textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
