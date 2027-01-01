import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../providers.dart';

/// 心语收藏夹（V3.2）：回看收藏的温柔句子，可设为桌面组件与今日主屏固定句。
Future<void> showFavoritesSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: XgTheme.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(XgTheme.radiusSheet)),
      ),
      builder: (_) => const FavoritesSheet(),
    );

class FavoritesSheet extends StatelessWidget {
  const FavoritesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.star_outline,
                          size: 19, color: XgTheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        '心语收藏夹 · ${state.favoriteQuotes.length}',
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
                    '收藏的句子只存在本机；设为固定句仅作用于 APP 主屏，'
                    '桌面 4×1 组件每天独立随机换一句，并可能抽到你从笔记存下的心语。',
                    style:
                        TextStyle(fontSize: XgTheme.fontLabel, height: 1.5, color: XgTheme.textSub),
                  ),
                  if (state.pinnedQuote != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.push_pin,
                            size: 14, color: XgTheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '已固定主屏一句，桌面组件仍每日随机',
                            style: TextStyle(
                                fontSize: XgTheme.fontLabel, color: XgTheme.primary),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: const Size(48, 48),
                                    ),
                          onPressed: () => state.pinQuote(null),
                          child: const Text('恢复每日一句',
                              style: TextStyle(fontSize: XgTheme.fontLabel)),
                        ),
                      ],
                    ),
                  ],
                  if (state.personalQuotes.isNotEmpty) ...[
                    Divider(height: 14, color: XgTheme.divider),
                    Row(
                      children: [
                        Icon(Icons.auto_awesome_outlined,
                            size: 15, color: XgTheme.primary),
                        const SizedBox(width: 6),
                        Text(
                          '我的心语 · ${state.personalQuotes.length}',
                          style: TextStyle(
                              fontSize: XgTheme.fontBody,
                              fontWeight: FontWeight.w600,
                              color: XgTheme.textMain),
                        ),
                        const Spacer(),
                        Text(
                          '来自你的笔记',
                          style:
                              TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.textSub),
                        ),
                      ],
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 170),
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            for (final item in state.personalQuotes) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.text,
                                        style: TextStyle(
                                          fontSize: XgTheme.fontBody,
                                          height: 1.5,
                                          color: state.pinnedQuote == item.text
                                              ? XgTheme.primary
                                              : XgTheme.textMain,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: state.pinnedQuote == item.text
                                          ? '取消固定'
                                          : '固定到主屏',
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        state.pinnedQuote == item.text
                                            ? Icons.push_pin
                                            : Icons.push_pin_outlined,
                                        size: 17,
                                        color: state.pinnedQuote == item.text
                                            ? XgTheme.primary
                                            : XgTheme.textSub,
                                      ),
                                      onPressed: () => state.pinQuote(
                                          state.pinnedQuote == item.text
                                              ? null
                                              : item.text),
                                    ),
                                    IconButton(
                                      tooltip: '移除这条心语',
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(Icons.delete_outline,
                                          size: 17, color: XgTheme.textSub),
                                      onPressed: () =>
                                          state.deletePersonalQuote(item.id),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: XgTheme.divider),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  Divider(height: 14, color: XgTheme.divider),
                  Expanded(
                    child: state.favoriteQuotes.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.star_border_outlined,
                                    size: 42,
                                    color: XgTheme.primary
                                        .withValues(alpha: 0.5)),
                                const SizedBox(height: 12),
                                Text('还没有收藏的心语',
                                    style: TextStyle(
                                        fontSize: XgTheme.fontSectionTitle,
                                        color: XgTheme.textMain)),
                                const SizedBox(height: 6),
                                Text(
                                  '在主屏「今日心语」点星标，就能把喜欢的话留在这里。',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: XgTheme.fontBody,
                                      height: 1.6,
                                      color: XgTheme.textSub),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: state.favoriteQuotes.length,
                            separatorBuilder: (_, _) => Divider(
                                height: 1, color: XgTheme.divider),
                            itemBuilder: (_, i) {
                              final quote = state.favoriteQuotes[i];
                              final pinned = state.pinnedQuote == quote;
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        quote,
                                        style: TextStyle(
                                          fontSize: XgTheme.fontBody,
                                          height: 1.5,
                                          color: pinned
                                              ? XgTheme.primary
                                              : XgTheme.textMain,
                                          fontWeight: pinned
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      tooltip:
                                          pinned ? '取消固定' : '设为固定句',
                                      icon: Icon(
                                        pinned ? Icons.push_pin : Icons.push_pin_outlined,
                                        size: 18,
                                        color: pinned
                                            ? XgTheme.primary
                                            : XgTheme.textSub,
                                      ),
                                      onPressed: () => state.pinQuote(
                                          pinned ? null : quote),
                                    ),
                                    IconButton(
                                      tooltip: '取消收藏',
                                      icon: Icon(Icons.star,
                                          size: 18, color: XgTheme.primary),
                                      onPressed: () =>
                                          state.toggleFavoriteQuote(quote),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await state.nextQuote();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('已换一句，点主屏星标即可收藏')),
                        );
                      }
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('换一句看看', style: TextStyle(fontSize: XgTheme.fontBody)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: XgTheme.primary,
                      side: BorderSide(color: XgTheme.primary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
