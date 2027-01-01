import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/self_understanding.dart';
import '../../core/theme.dart';
import 'xg_page.dart';

/// 一分钟情绪小课：4 张白话卡片，可随时关闭，不占主屏入口。
/// 全部由本地引擎基于用户自己的日记生成，不联网、不依赖 AI。
Future<void> showEmotionLessonSheet(
  BuildContext context, {
  List<LessonCard>? lessons,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: XgTheme.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(XgTheme.radiusCard)),
      ),
      builder: (_) => EmotionLessonSheet(lessons: lessons),
    );

class EmotionLessonSheet extends StatefulWidget {
  final List<LessonCard>? lessons;

  const EmotionLessonSheet({super.key, this.lessons});

  @override
  State<EmotionLessonSheet> createState() => _EmotionLessonSheetState();
}

class _EmotionLessonSheetState extends State<EmotionLessonSheet> {
  int _page = 0;
  late final List<LessonCard> _lessons =
      widget.lessons ?? SelfUnderstanding.lessons(const []);

  @override
  Widget build(BuildContext context) {
    final lesson = _lessons[_page];
    final last = _page == _lessons.length - 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '一分钟了解自己的情绪',
                    style: TextStyle(
                        fontSize: XgTheme.fontSectionTitle,
                        fontWeight: FontWeight.w600,
                        color: XgTheme.textMain),
                  ),
                  const Spacer(),
                  Text(
                    '${_page + 1} / ${_lessons.length}',
                    style: TextStyle(fontSize: XgTheme.fontBody, color: XgTheme.textSub),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 页码进度条
              Row(
                children: [
                  for (var i = 0; i < _lessons.length; i++) ...[
                    Expanded(
                      child: AnimatedContainer(
                        duration: XgMotion.duration(context, XgMotion.normal),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _page
                              ? XgTheme.primary
                              : XgTheme.divider,
                          borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                        ),
                      ),
                    ),
                    if (i < _lessons.length - 1) const SizedBox(width: 6),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                child: AnimatedSwitcher(
                  duration: XgMotion.duration(context, XgMotion.normal),
                  switchInCurve: XgMotion.standard,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.04, 0),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: SingleChildScrollView(
                    key: ValueKey<int>(_page),
                    child: XgCard(padding: EdgeInsets.zero, 
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lesson.title,
                              style: TextStyle(
                                  fontSize: XgTheme.fontPageTitle,
                                  fontWeight: FontWeight.w600,
                                  height: 1.45,
                                  color: XgTheme.textMain),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              lesson.body,
                              style: TextStyle(
                                  fontSize: XgTheme.fontBody,
                                  height: 1.75,
                                  color: XgTheme.textMain),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: XgTheme.primarySoft.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                              ),
                              child: Text(
                                lesson.example,
                                style: TextStyle(
                                    fontSize: XgTheme.fontBody,
                                    height: 1.7,
                                    color: XgTheme.primary),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              lesson.footnote,
                              style: TextStyle(
                                  fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (_page > 0)
                    TextButton(
                      onPressed: () => setState(() => _page--),
                      child: const Text('上一张'),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () {
                      if (last) {
                        Navigator.pop(context);
                      } else {
                        setState(() => _page++);
                      }
                    },
                    child: Text(last ? '我知道了' : '下一张'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
