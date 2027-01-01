import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/emotion_scale.dart';
import '../../core/phase_profile.dart';
import '../../core/self_understanding.dart';
import '../../core/theme.dart';
import '../providers.dart';
import '../widgets/xg_page.dart';

/// V3.8.1「这一阶段的你」二级详情页。
/// 从洞察页顶部入口进入，不新增底部 Tab；全部内容由本地事实源计算。
class PhaseProfilePage extends StatelessWidget {
  const PhaseProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Consumer<AppState>(
      builder: (context, state, _) {
        final profile = state.phaseProfile;
        final cfg = state.aiConfig;
        final avgV = profile.avgValence;
        final avgA = profile.avgArousal;
        final swingWord = !profile.isMature
            ? ''
            : (profile.valenceSwing >= 18
                ? '起伏较明显'
                : (profile.valenceSwing >= 9 ? '有些波动' : '比较平稳'));

        return Scaffold(
          appBar: AppBar(title: const Text('这一阶段的你')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              XgCard(padding: EdgeInsets.zero, 
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_graph_outlined,
                              color: XgTheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '最近 ${PhaseProfile.windowDays} 天的心境切片',
                              style: TextStyle(
                                  fontSize: XgTheme.fontSectionTitle,
                                  fontWeight: FontWeight.w600,
                                  color: XgTheme.textMain),
                            ),
                          ),
                          Text(
                            profile.rangeLabel,
                            style: TextStyle(
                                fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '这不是性格测试，也不是给你贴标签。'
                        '它只从本机最近 28 天的日记里统计反复出现的感受与场景，'
                        '会随着日子慢慢变化，不是对你的定义。',
                        style: TextStyle(
                            fontSize: XgTheme.fontBody, height: 1.65, color: XgTheme.textSub),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (!profile.isMature)
                XgCard(padding: EdgeInsets.zero, 
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      children: [
                        Icon(Icons.eco_outlined,
                            size: 40,
                            color: XgTheme.primary.withValues(alpha: 0.6)),
                        const SizedBox(height: 12),
                        Text(
                          '最近 28 天已记录 ${profile.diaryCount} 篇，'
                          '再写 ${PhaseProfile.minDiaries - profile.diaryCount} 篇，'
                          '就能看到这一阶段的自己。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: XgTheme.fontBody,
                              height: 1.6,
                              color: XgTheme.textMain),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                XgCard(padding: EdgeInsets.zero, 
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.summary,
                          style: TextStyle(
                              fontSize: XgTheme.fontSectionTitle,
                              height: 1.7,
                              color: XgTheme.textMain),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _StatTile(
                                label: '心里',
                                value: SelfUnderstanding.comfortLabel(avgV),
                                sub: '平均 $avgV / 100 · $swingWord',
                                color: XgTheme.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _StatTile(
                                label: '身体',
                                value: SelfUnderstanding.energyLabel(
                                    avgA, valence: avgV),
                                sub: '平均 $avgA / 100',
                                color: XgTheme.warning,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.self_improvement_outlined,
                                size: 15, color: XgTheme.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                EmotionScale.copingLabel(avgV, avgA),
                                style: TextStyle(
                                    fontSize: XgTheme.fontBody, color: XgTheme.primary),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                XgCard(padding: EdgeInsets.zero, 
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '反复出现的线索',
                          style: TextStyle(
                              fontSize: XgTheme.fontBody,
                              fontWeight: FontWeight.w600,
                              color: XgTheme.textMain),
                        ),
                        const SizedBox(height: 12),
                        _ChipRow('常见情绪', profile.topEmotions),
                        if (profile.topScenes.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _ChipRow('常见场景', profile.topScenes),
                        ],
                        if (profile.topPeriods.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _ChipRow('常写时段', profile.topPeriods),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              XgCard(padding: EdgeInsets.zero, 
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.tune_outlined,
                              size: 18, color: XgTheme.primary),
                          SizedBox(width: 8),
                          Text(
                            'AI 会知道什么',
                            style: TextStyle(
                                fontSize: XgTheme.fontBody,
                                fontWeight: FontWeight.w600,
                                color: XgTheme.textMain),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '这张卡完全在本机统计，不含日记原文。'
                        '只有在你授权 AI 解读单篇或周报时，才会作为语境一起发送，'
                        '帮助 AI 理解「这句还行」放在这一周里是什么分量。',
                        style: TextStyle(
                            fontSize: XgTheme.fontBody, height: 1.6, color: XgTheme.textSub),
                      ),
                      if (profile.aiContextCard.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: XgTheme.primarySoft.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                          ),
                          child: Text(
                            profile.aiContextCard,
                            style: TextStyle(
                                fontSize: XgTheme.fontLabel,
                                height: 1.6,
                                color: XgTheme.textMain),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('随授权 AI 请求附带这张卡',
                            style: TextStyle(fontSize: XgTheme.fontBody)),
                        subtitle: const Text(
                          '关闭后，AI 解读只看当篇日记与当周材料',
                          style: TextStyle(fontSize: XgTheme.fontLabel),
                        ),
                        activeThumbColor: XgTheme.primary,
                        value: cfg.includePhaseProfile,
                        onChanged: (v) => state.updateConfig(
                            cfg.copyWith(includePhaseProfile: v)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _StatTile({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: XgTheme.fontLabel, color: color)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
                fontSize: XgTheme.fontBody, fontWeight: FontWeight.w600, color: color),
          ),
          const SizedBox(height: 4),
          Text(sub,
              style: TextStyle(fontSize: XgTheme.fontCaption, color: color.withValues(alpha: 0.8))),
        ],
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  final String label;
  final List<String> items;

  const _ChipRow(this.label, this.items);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: XgTheme.fontLabel, color: XgTheme.textSub)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: items
              .map(
                (w) => Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: XgTheme.primarySoft,
                    borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                  ),
                  child: Text(w,
                      style: TextStyle(
                          fontSize: XgTheme.fontBody, color: XgTheme.primary)),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
