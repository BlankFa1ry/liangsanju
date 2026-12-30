import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/ai_service.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import 'analysis_card.dart';

/// 统一的 AI 分析流程：上传前知情确认 -> 执行 -> 结果展示。
Future<void> showAnalyzeFlow(BuildContext context, Diary diary) async {
  final state = context.read<AppState>();
  final config = state.aiConfig;

  if (config.confirmBeforeUpload && config.isConfigured) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('发送这条日记进行 AI 解读？'),
        content: Text(
          '仅这一条日记正文会发送到你配置的接口：\n${config.completionsUrl}\n\n'
          '未开启分析时，所有日记只保存在本机。',
          style: const TextStyle(fontSize: XgTheme.fontBody, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认发送'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
  }

  if (!context.mounted) return;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: XgTheme.primary),
            SizedBox(height: 16),
            Text('正在温柔地阅读…', style: TextStyle(fontSize: XgTheme.fontBody)),
          ],
        ),
      ),
    ),
  );

  AiResult result;
  try {
    result = await state.analyzeDiary(diary);
  } finally {
    if (context.mounted) Navigator.pop(context); // 关闭加载弹窗
  }

  if (!context.mounted) return;
  await showAnalysisDetailDialog(
    context,
    result.analysis,
    fallbackReason: result.fallbackReason,
    onReanalyze: () => showAnalyzeFlow(context, diary),
  );
}

/// V3.8.2：打开已有解读详情（不联网、不扣 token），仅展示解读本身，不贴日记原文。
Future<void> showAnalysisDetailDialog(
  BuildContext context,
  AiAnalysis initial, {
  String? fallbackReason,
  Future<void> Function()? onReanalyze,
}) async {
  final state = context.read<AppState>();
  final history = state.analysisHistoryFor(initial.diaryId);
  AiAnalysis current = initial;
  final available = history.isEmpty ? [initial] : history;

  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final isLatest = available.isNotEmpty &&
            available.first.id == current.id;
        final time = DateTime.fromMillisecondsSinceEpoch(current.createdAt);
        return AlertDialog(
          title: Row(
            children: [
              const Text('情绪回响'),
              const Spacer(),
              Text(
                '${time.month}/${time.day} ${time.hour}:${time.minute.toString().padLeft(2, '0')}',
                style:
                    TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (available.length > 1) ...[
                  Wrap(
                    spacing: 6,
                    children: [
                      for (var i = 0; i < available.length; i++)
                        ChoiceChip(
                          label: Text(i == 0 ? '最新' : '历史 $i'),
                          selected: available[i].id == current.id,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) =>
                              setLocal(() => current = available[i]),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                AnalysisCard(
                  analysis: current,
                  fallbackReason: isLatest ? fallbackReason : null,
                ),
                if (current.source == 'ai' &&
                    (current.provider.isNotEmpty || current.model.isNotEmpty)) ...[
                  const SizedBox(height: 8),
                  Text(
                    '由 ${current.provider}${current.model.isEmpty ? '' : ' · ${current.model}'} 润色',
                    style: TextStyle(
                        fontSize: XgTheme.fontCaption, color: XgTheme.textSub),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (onReanalyze != null)
              Semantics(
                label: '重新解读这篇日记',
                button: true,
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onReanalyze();
                  },
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('重新解读'),
                ),
              ),
            Semantics(
              label: '收下这份解读',
              button: true,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('收下'),
              ),
            ),
          ],
        );
      },
    ),
  );
}
