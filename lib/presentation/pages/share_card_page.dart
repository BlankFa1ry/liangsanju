import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/xg_vectors.dart';
import '../widgets/xg_button.dart';
import '../widgets/xg_page.dart';
import '../widgets/xg_star_icon.dart';

import '../widgets/xg_toast.dart';
/// V1.0 今日一句分享卡（1:1 与 3:4）：
/// - 纯 Flutter Canvas（CustomPainter + 固定纸感色）排好版，经 RepaintBoundary 导出 PNG；
/// - 不出现连续天数、情绪评分、日记正文、昵称头像；
/// - 底部 Primary「发给朋友」+ Tonal「存到相册」，V8 三颗小星绕右上角星撒开（一次性 400ms）。
class ShareCardPage extends StatefulWidget {
  final String quote;
  final bool personal;

  const ShareCardPage({super.key, required this.quote, this.personal = false});

  @override
  State<ShareCardPage> createState() => _ShareCardPageState();
}

class _ShareCardPageState extends State<ShareCardPage> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _vertical = true; // true=3:4 竖图，false=1:1 方图
  bool _busy = false;

  double get _aspect => _vertical ? 3 / 4 : 1;

  Future<File> _writePng(String prefix) async {
    final boundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) throw StateError('分享卡尚未就绪');
    final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) throw StateError('导出图片失败');
    Directory dir;
    try {
      dir = await getExternalStorageDirectory() ??
          await getDocumentsDirectoryFallback();
    } catch (_) {
      dir = await getDocumentsDirectoryFallback();
    }
    final now = DateTime.now();
    final stamp = '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/$prefix$stamp.png');
    await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    return file;
  }

  Future<Directory> getDocumentsDirectoryFallback() =>
      getApplicationDocumentsDirectory();

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _writePng('两三句_今日一句_');
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png', name: '两三句-今日一句.png')],
          subject: '两三句 · 今日一句',
        ),
      );
    } catch (_) {
      if (mounted) {
        showXgToast(context, '分享卡生成失败，请稍后再试', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _writePng('两三句_今日一句_');
      if (!mounted) return;
      showXgToast(context, '已保存图片：${file.path}');
    } catch (_) {
      if (mounted) {
        showXgToast(context, '保存失败，请稍后再试', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final reduced = XgMotion.reduced(context);
    return Scaffold(
      backgroundColor: XgTheme.background,
      body: XgBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 20, 4),
                child: Row(
                  children: [
                    XgIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: '返回',
                      onPressed: () => Navigator.maybePop(context),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '今日一句分享卡',
                            style: TextStyle(
                              fontSize: XgTheme.fontSectionTitle,
                              fontWeight: FontWeight.w800,
                              color: XgTheme.textMain,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.personal ? '把这句话，轻轻递给朋友' : '把今天的这一句，分享出去',
                            style: TextStyle(
                              fontSize: XgTheme.fontCaption,
                              color: XgTheme.textSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 372),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(XgTheme.radiusSheet),
                          boxShadow: [
                            BoxShadow(
                              color: XgTheme.cardShadow,
                              blurRadius: 32,
                              offset: const Offset(0, 16),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(XgTheme.radiusSheet),
                          child: RepaintBoundary(
                            key: _boundaryKey,
                            child: _ShareCardFace(
                              quote: widget.quote,
                              personal: widget.personal,
                              aspect: _aspect,
                              vertical: _vertical,
                              animateSparkle: !reduced,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RatioChip(
                      label: '3:4 竖图',
                      selected: _vertical,
                      onTap: () => setState(() => _vertical = true),
                    ),
                    const SizedBox(width: 10),
                    _RatioChip(
                      label: '1:1 方图',
                      selected: !_vertical,
                      onTap: () => setState(() => _vertical = false),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: XgButton(
                        label: _busy ? '处理中…' : '发给朋友',
                        expand: true,
                        height: 46,
                        icon: Icons.ios_share_rounded,
                        onPressed: _busy ? null : _share,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: XgButton(
                        label: '存到相册',
                        variant: XgButtonVariant.tonal,
                        expand: true,
                        height: 46,
                        icon: Icons.download_rounded,
                        onPressed: _busy ? null : _save,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatioChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RatioChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? XgTheme.primarySoft : XgTheme.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? XgTheme.primary : XgTheme.divider,
          width: 1.2,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              fontSize: XgTheme.fontLabel,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? XgTheme.primary : XgTheme.textSub,
            ),
          ),
        ),
      ),
    );
  }
}

/// 分享卡画面：固定 360 逻辑宽的纸面，按比例整体缩放，导出时按 1080 像素重绘。
/// V1.1.1 重做：融入 N4 应用图标元素（深墨绿印记 + 米白日记本 + 金色四角星），
/// 底纹改为晨雾渐变 + 柔光光晕，配上日期胶囊与金句排版，整张更像一张拿得出手的卡片。
class _ShareCardFace extends StatelessWidget {
  final String quote;
  final bool personal;
  final double aspect;
  final bool vertical;
  final bool animateSparkle;

  const _ShareCardFace({
    required this.quote,
    required this.personal,
    required this.aspect,
    required this.vertical,
    required this.animateSparkle,
  });

  @override
  Widget build(BuildContext context) {
    const w = 360.0;
    final h = w / aspect;
    final now = DateTime.now();
    final date = '${now.month}月${now.day}日';
    final topPad = vertical ? 104.0 : 82.0;
    final bottomPad = vertical ? 116.0 : 92.0;
    return AspectRatio(
      aspectRatio: aspect,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ShareCardPaperPainter(vertical: vertical),
                ),
              ),
              // 品牌标识：与 N4 应用图标同源的墨绿印记。
              Positioned(
                left: 24,
                top: vertical ? 26 : 22,
                child: Row(
                  children: [
                    const _AppSeal(size: 42),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '两三句',
                          style: TextStyle(
                            fontSize: XgTheme.fontBodyLg,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                            color: XgTheme.paperInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          personal ? '我的心语' : '今日一句',
                          style: TextStyle(
                            fontSize: XgTheme.fontCaption,
                            color: XgTheme.paperSub,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // 日期胶囊 + 右上角小星撒开。
              Positioned(
                right: 22,
                top: vertical ? 30 : 26,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: XgTheme.paperBg.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                    border: Border.all(
                      color: XgTheme.paperLine.withValues(alpha: 0.9),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    date,
                    style: TextStyle(
                      fontSize: XgTheme.fontCaption,
                      fontWeight: FontWeight.w600,
                      color: XgTheme.paperSub,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 18,
                right: 18,
                child: IgnorePointer(
                  child: XgSparkleRadial(
                    size: 64,
                    color: XgTheme.accentGold,
                    count: 3,
                    duration: XgMotion.sparkle,
                    animate: animateSparkle,
                  ),
                ),
              ),
              // 主句：金星引题 + 金句 + 细线收尾。
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(32, topPad, 32, bottomPad),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        XgStarIcon(
                          size: 18,
                          color: XgTheme.accentGold,
                          filled: true,
                        ),
                        SizedBox(height: vertical ? 18 : 12),
                        Text(
                          '“$quote”',
                          textAlign: TextAlign.center,
                          maxLines: vertical ? 5 : 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: vertical
                                ? XgTheme.fontShare3x4
                                : XgTheme.fontShare1x1,
                            fontWeight: FontWeight.w800,
                            height: 1.55,
                            color: XgTheme.paperInk,
                          ),
                        ),
                        SizedBox(height: vertical ? 18 : 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 26,
                              height: 1,
                              color: XgTheme.accentGold.withValues(alpha: 0.55),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: XgStarIcon(
                                size: 9,
                                color: XgTheme.accentGold,
                                filled: true,
                              ),
                            ),
                            Container(
                              width: 26,
                              height: 1,
                              color: XgTheme.accentGold.withValues(alpha: 0.55),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // 底部落款。
              Positioned(
                left: 26,
                right: 26,
                bottom: vertical ? 30 : 24,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '两三句 · 每天写两三句给自己',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: XgTheme.fontCaption,
                          fontWeight: FontWeight.w600,
                          color: XgTheme.paperSub,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    XgStarIcon(
                      size: 13,
                      color: XgTheme.paperBrand.withValues(alpha: 0.75),
                      filled: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// N4 应用图标同源印记：深墨绿圆角底 + 米白日记本 + 金色四角星。
class _AppSeal extends StatelessWidget {
  final double size;

  const _AppSeal({required this.size});

  @override
  Widget build(BuildContext context) {
    final notebookW = size * 0.52;
    final notebookH = size * 0.62;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [XgTheme.brandSeal, XgTheme.brandSealDeep],
        ),
        boxShadow: [
          BoxShadow(
            color: XgTheme.brandSealDeep.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: size * 0.18,
            top: size * 0.19,
            child: Container(
              width: notebookW,
              height: notebookH,
              decoration: BoxDecoration(
                color: XgTheme.brandCream,
                borderRadius: BorderRadius.circular(XgTheme.radiusSmall * 0.32),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: notebookW * 0.52,
                    height: 1.4,
                    color: XgTheme.brandSeal.withValues(alpha: 0.28),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: notebookW * 0.36,
                    height: 1.4,
                    color: XgTheme.brandSeal.withValues(alpha: 0.18),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: size * 0.08,
            top: size * 0.08,
            child: XgStarIcon(
              size: size * 0.42,
              color: XgTheme.brandGold,
              filled: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareCardPaperPainter extends CustomPainter {
  final bool vertical;

  const _ShareCardPaperPainter({required this.vertical});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // 纸面底：主题纸白 + 主色柔雾 + 一点暖金，随四套主题一起换气质。
    final baseA = Color.lerp(XgTheme.paperBg, XgTheme.primarySoft, 0.55)!;
    final baseB = XgTheme.paperBg;
    final baseC = Color.lerp(XgTheme.paperBg, XgTheme.accentGold, 0.10)!;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [baseA, baseB, baseC],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    // 右上角暖金柔光 + 左下角主色柔光。
    final goldGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          XgTheme.accentGold.withValues(alpha: 0.20),
          XgTheme.accentGold.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.94, size.height * 0.08),
          radius: size.width * 0.55,
        ),
      );
    canvas.drawRect(rect, goldGlow);
    final primaryGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          XgTheme.primary.withValues(alpha: 0.14),
          XgTheme.primary.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.05, size.height * 0.94),
          radius: size.width * 0.62,
        ),
      );
    canvas.drawRect(rect, primaryGlow);

    // 纸感细点：规则散点铺一层极淡的颗粒，避免大片纯色的单调。
    final dot = Paint()..color = XgTheme.paperSub.withValues(alpha: 0.09);
    final step = vertical ? 26.0 : 24.0;
    for (double y = step; y < size.height; y += step) {
      for (double x = step * 0.7; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 0.8, dot);
      }
    }

    // 环抱文字的大四角星水印与右下角小星，呼应品牌星标。
    final bigStar = xgStarPath(
      Offset(size.width * 0.88, size.height * 0.82),
      size.width * 0.26,
      innerRatio: 0.30,
    );
    canvas.drawPath(
      bigStar,
      Paint()..color = XgTheme.primary.withValues(alpha: 0.07),
    );
    final smallStar = xgStarPath(
      Offset(size.width * 0.12, size.height * 0.30),
      size.width * 0.055,
      innerRatio: 0.30,
    );
    canvas.drawPath(
      smallStar,
      Paint()..color = XgTheme.accentGold.withValues(alpha: 0.42),
    );
    final tinyStar = xgStarPath(
      Offset(size.width * 0.90, size.height * 0.42),
      size.width * 0.032,
      innerRatio: 0.30,
    );
    canvas.drawPath(
      tinyStar,
      Paint()..color = XgTheme.accentGold.withValues(alpha: 0.34),
    );

    // 内描边细框，像一张装裱好的卡片。
    final frame = RRect.fromRectAndRadius(
      rect.deflate(10),
      const Radius.circular(XgTheme.radiusSmall),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = XgTheme.paperLine.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _ShareCardPaperPainter oldDelegate) =>
      oldDelegate.vertical != vertical;
}
