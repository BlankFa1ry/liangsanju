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
          style: const TextStyle(fontSize: 13, height: 1.6),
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
    builder: (_) => const Dialog(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: XgTheme.primary),
            SizedBox(height: 16),
            Text('正在温柔地阅读…', style: TextStyle(fontSize: 14)),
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
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('情绪回响'),
      content: SingleChildScrollView(
        child: AnalysisCard(
          analysis: result.analysis,
          fallbackReason: result.fallbackReason,
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('收下'),
        ),
      ],
    ),
  );
}
