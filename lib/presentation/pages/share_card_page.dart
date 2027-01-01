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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('分享卡生成失败，请稍后再试')),
        );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已保存图片：${file.path}')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('保存失败，请稍后再试')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = XgMotion.reduced(context);
    return Scaffold(
      appBar: AppBar(title: const Text('今日一句分享卡')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                  child: RepaintBoundary(
                    key: _boundaryKey,
                    child: _ShareCardFace(
                      quote: widget.quote,
                      aspect: _aspect,
                      vertical: _vertical,
                      animateSparkle: !reduced,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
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
                      onPressed: _busy ? null : _share,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: XgButton(
                      label: '存到相册',
                      variant: XgButtonVariant.tonal,
                      expand: true,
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
class _ShareCardFace extends StatelessWidget {
  final String quote;
  final double aspect;
  final bool vertical;
  final bool animateSparkle;

  const _ShareCardFace({
    required this.quote,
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
    return AspectRatio(
      aspectRatio: aspect,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            children: [
              // 纸面底 + 细微纸纹 + 右上四角星（全部 Canvas 矢量绘制）。
              Positioned.fill(
                child: CustomPaint(
                  painter: _ShareCardPaperPainter(starSize: 26),
                ),
              ),
              // V8：三颗小星绕右上角星撒开停住（400ms 一次性）。
              Positioned(
                top: 14,
                right: 14,
                child: XgSparkleRadial(
                  size: 86,
                  color: XgTheme.accentGold,
                  count: 3,
                  duration: XgMotion.sparkle,
                  animate: animateSparkle,
                ),
              ),
              Positioned(
                left: 26,
                top: 24,
                child: Text(
                  '两三句',
                  style: TextStyle(
                    fontSize: XgTheme.fontCaption,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: XgTheme.paperBrand,
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(30, 64, 30, 92),
                  child: Center(
                    child: Text(
                      '“$quote”',
                      textAlign: TextAlign.center,
                      maxLines: vertical ? 4 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: vertical
                            ? XgTheme.fontShare3x4
                            : XgTheme.fontShare1x1,
                        fontWeight: FontWeight.w700,
                        height: 1.55,
                        color: XgTheme.paperInk,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 28,
                right: 28,
                bottom: 66,
                child: Container(height: 1, color: XgTheme.paperLine),
              ),
              Positioned(
                left: 28,
                right: 28,
                bottom: 32,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '两三句 · 每天写两三句给自己',
                      style: TextStyle(
                        fontSize: XgTheme.fontCaption,
                        color: XgTheme.paperSub,
                        letterSpacing: 0.2,
                      ),
                    ),
                    Text(
                      date,
                      style: TextStyle(
                        fontSize: XgTheme.fontCaption,
                        color: XgTheme.paperSub,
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

class _ShareCardPaperPainter extends CustomPainter {
  final double starSize;

  const _ShareCardPaperPainter({required this.starSize});

  @override
  void paint(Canvas canvas, Size size) {
    // 纸面底。
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = XgTheme.paperBg,
    );
    // 轻微纸感：两道极淡的暖色横向纹理，不抢文字。
    final grain = Paint()
      ..color = XgTheme.paperLine.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * (0.18 * i + 0.06);
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 6), grain);
    }
    // 右上角金色四角星。
    final center = Offset(size.width - 38, 38);
    final path = xgStarPath(center, starSize * 0.5, innerRatio: 0.42);
    canvas.drawPath(path, Paint()..color = XgTheme.accentGold);
  }

  @override
  bool shouldRepaint(covariant _ShareCardPaperPainter oldDelegate) =>
      oldDelegate.starSize != starSize;
}
