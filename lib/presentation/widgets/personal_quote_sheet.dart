import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/quote_selector.dart';
import '../../core/theme.dart';
import '../providers.dart';

/// 把笔记里的一句话设为「我的心语」（V3.4）。
/// - 自动从正文提取候选短句，用户也可直接改写；
/// - 保存后进入「今日心语」与桌面组件的随机池，偶尔自己翻到，给自己一个惊喜。
Future<void> showPersonalQuoteSheet(
  BuildContext context,
  String diaryId, {
  String? content,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: XgTheme.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(XgTheme.radiusSheet)),
      ),
      builder: (_) => PersonalQuoteSheet(diaryId: diaryId, content: content),
    );

class PersonalQuoteSheet extends StatefulWidget {
  final String diaryId;
  final String? content;

  const PersonalQuoteSheet({
    super.key,
    required this.diaryId,
    this.content,
  });

  @override
  State<PersonalQuoteSheet> createState() => _PersonalQuoteSheetState();
}

class _PersonalQuoteSheetState extends State<PersonalQuoteSheet> {
  late final TextEditingController _ctrl;
  late final List<String> _candidates;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final text = widget.content ??
        state.diaries.where((d) => d.id == widget.diaryId).firstOrNull?.content ??
        '';
    final existing = state.personalQuoteFor(widget.diaryId);
    _candidates = QuoteSelector.extractCandidates(text);
    _ctrl = TextEditingController(text: existing?.text ?? (_candidates.firstOrNull ?? ''));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  bool get _valid {
    final len = _ctrl.text.trim().length;
    return len >= QuoteSelector.minLength && len <= QuoteSelector.maxLength;
  }

  Future<void> _save() async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    try {
      final state = context.read<AppState>();
      await state.savePersonalQuote(
        diaryId: widget.diaryId,
        text: _ctrl.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已存为我的心语，它会悄悄出现在今日心语与桌面组件里'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    final state = context.read<AppState>();
    await state.removePersonalQuoteForDiary(widget.diaryId);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已取消这篇笔记的心语')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final existing = state.personalQuoteFor(widget.diaryId);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20, 14, 20, 20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_outlined,
                    size: 19, color: XgTheme.primary),
                const SizedBox(width: 8),
                Text(
                  '把这句话留给自己',
                  style: TextStyle(
                      fontSize: XgTheme.fontSectionTitle,
                      fontWeight: FontWeight.w600,
                      color: XgTheme.textMain),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '选一句或自己改写，之后它会随机出现在「今日心语」和桌面组件里，'
              '像给未来的自己留一个小惊喜。只存在本机。',
              style: TextStyle(fontSize: XgTheme.fontLabel, height: 1.6, color: XgTheme.textSub),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              onChanged: (_) => setState(() {}),
              maxLength: QuoteSelector.maxLength,
              style: TextStyle(fontSize: XgTheme.fontSectionTitle, height: 1.6, color: XgTheme.textMain),
              decoration: InputDecoration(
                hintText: '写一句想留给自己的话…',
                filled: true,
                fillColor: XgTheme.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(XgTheme.radiusButton),
                  borderSide: BorderSide(color: XgTheme.divider),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(XgTheme.radiusButton),
                  borderSide: BorderSide(color: XgTheme.divider),
                ),
              ),
            ),
            if (!_valid)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '需 ${QuoteSelector.minLength}~${QuoteSelector.maxLength} 个字',
                  style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.warning),
                ),
              ),
            if (_candidates.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '从这篇笔记里挑一句',
                style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final candidate in _candidates)
                    ChoiceChip(
                      label: Text(
                        candidate,
                        style: TextStyle(
                          fontSize: XgTheme.fontLabel,
                          color: _ctrl.text.trim() == candidate
                              ? XgTheme.onPrimary
                              : XgTheme.textMain,
                        ),
                      ),
                      selected: _ctrl.text.trim() == candidate,
                      showCheckmark: false,
                      selectedColor: XgTheme.primary,
                      backgroundColor: XgTheme.background,
                      side: BorderSide(
                        color: _ctrl.text.trim() == candidate
                            ? XgTheme.primary
                            : XgTheme.divider,
                      ),
                      onSelected: (_) => setState(() => _ctrl.text = candidate),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                if (existing != null)
                  TextButton(
                    onPressed: _remove,
                    child: Text(
                      '取消心语',
                      style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.danger),
                    ),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _valid && !_saving ? _save : null,
                  icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                  label: Text(
                    existing == null ? '存为我的心语' : '更新心语',
                    style: const TextStyle(fontSize: XgTheme.fontBody),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
