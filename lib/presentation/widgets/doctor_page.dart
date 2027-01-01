import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants.dart';
import '../../core/emotion_model.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/xg_vectors.dart';
import '../providers.dart';
import 'xg_button.dart';

/// P2 · 洞察页顶部入口卡：「给医生看的一页纸」。
/// - 左上折角 12px 小三角（两笔画出纸页感），无金色、不奖励化（L0 内容入口）；
/// - 按下整体下沉 1px；点击后从卡片位置容器变换展开成全屏纸页（C4，不回弹）。
class DoctorOnePageEntryCard extends StatefulWidget {
  const DoctorOnePageEntryCard({super.key});

  @override
  State<DoctorOnePageEntryCard> createState() => _DoctorOnePageEntryCardState();
}

class _DoctorOnePageEntryCardState extends State<DoctorOnePageEntryCard> {
  final GlobalKey _key = GlobalKey();
  bool _pressed = false;

  Future<void> _open() async {
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    final rect = (box == null || !box.hasSize)
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    await Navigator.of(context).push<void>(
      XgMorphRoute<void>(
        fromRect: rect,
        fromRadius: XgTheme.radiusCard,
        builder: (_) => const DoctorOnePagePreviewPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = XgMotion.reduced(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: _open,
      child: AnimatedContainer(
        key: _key,
        duration: reduced ? Duration.zero : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _pressed ? 1 : 0, 0),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: XgTheme.surface,
          borderRadius: BorderRadius.circular(XgTheme.radiusCard),
          border: Border.all(color: XgTheme.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          painter: _FoldCornerPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '给医生看的一页纸',
                        style: TextStyle(
                          fontSize: XgTheme.fontSectionTitle,
                          fontWeight: FontWeight.w700,
                          color: XgTheme.textMain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '把最近的状态整理成一页，可导出 PDF / 图片',
                        style: TextStyle(
                          fontSize: XgTheme.fontLabel,
                          color: XgTheme.textSub,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: XgTheme.textSub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 左上 12px 折角：两笔短线画出纸页被翻起的观感。
class _FoldCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const s = 12.0;
    final paint = Paint()
      ..color = XgTheme.divider
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(0, s)
      ..lineTo(s, 0);
    canvas.drawPath(path, paint);
    final fill = Path()
      ..moveTo(0, s)
      ..lineTo(s, 0)
      ..lineTo(s, s)
      ..close();
    canvas.drawPath(fill, Paint()..color = XgTheme.divider.withValues(alpha: 0.45));
  }

  @override
  bool shouldRepaint(covariant _FoldCornerPainter oldDelegate) => false;
}

/// 一页纸数据快照：全部来自本地日记，最近 30 天，脱敏（无精确时间、无账号信息）。
class _DoctorSummary {
  final DateTime from;
  final DateTime to;
  final int entries;
  final int days;
  final double avgMood;
  final List<String> topEmotions;
  final List<MapEntry<String, int>> weekly;
  final List<String> excerpts;

  const _DoctorSummary({
    required this.from,
    required this.to,
    required this.entries,
    required this.days,
    required this.avgMood,
    required this.topEmotions,
    required this.weekly,
    required this.excerpts,
  });

  static _DoctorSummary build(List diaries, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final from = today.subtract(const Duration(days: 29));
    final recent = diaries.where((dynamic d) {
      final t = d.createdTime as DateTime;
      return !t.isBefore(from) && !t.isAfter(today.add(const Duration(days: 1)));
    }).toList()
      ..sort((a, b) =>
          (b.createdTime as DateTime).compareTo(a.createdTime as DateTime));

    final daySet = <String>{};
    var moodSum = 0;
    final emotionCount = <String, int>{};
    for (final dynamic d in recent) {
      final t = d.createdTime as DateTime;
      daySet.add('${t.year}-${t.month}-${t.day}');
      moodSum += (d.moodScore as int);
      for (final e in (d.emotions as List).cast<String>()) {
        if (EmotionCatalog.byKey.containsKey(e)) {
          emotionCount[e] = (emotionCount[e] ?? 0) + 1;
        }
      }
    }
    final sortedEmotions = emotionCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sortedEmotions.take(5).map((e) => EmotionCatalog.labelOf(e.key)).toList();

    // 最近 4 个自然周（周一为一周开始），从旧到新。
    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    final weekly = <MapEntry<String, int>>[];
    for (var i = 3; i >= 0; i--) {
      final start = thisMonday.subtract(Duration(days: 7 * i));
      final end = start.add(const Duration(days: 7));
      final count = recent.where((dynamic d) {
        final t = d.createdTime as DateTime;
        return !t.isBefore(start) && t.isBefore(end);
      }).length;
      weekly.add(MapEntry(i == 0 ? '本周' : '$i周前', count));
    }

    final excerpts = <String>[];
    for (final dynamic d in recent) {
      final raw = (d.content as String).replaceAll(RegExp(r'\s+'), ' ').trim();
      if (raw.isEmpty) continue;
      excerpts.add(raw.length > 60 ? '${raw.substring(0, 60)}…' : raw);
      if (excerpts.length >= 3) break;
    }

    return _DoctorSummary(
      from: from,
      to: today,
      entries: recent.length,
      days: daySet.length,
      avgMood: recent.isEmpty ? 0 : moodSum / recent.length,
      topEmotions: top,
      weekly: weekly,
      excerpts: excerpts,
    );
  }
}

/// 一页纸预览页（L0 安静区）：固定纸感配色，无庆祝、无金色、页面内容本身无动效。
class DoctorOnePagePreviewPage extends StatefulWidget {
  const DoctorOnePagePreviewPage({super.key});

  @override
  State<DoctorOnePagePreviewPage> createState() =>
      _DoctorOnePagePreviewPageState();
}

class _DoctorOnePagePreviewPageState extends State<DoctorOnePagePreviewPage> {
  final GlobalKey _paperKey = GlobalKey();
  bool _busy = false;

  Future<ui.Image> _capture() async {
    final boundary = _paperKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) throw StateError('纸页尚未就绪');
    return boundary.toImage(pixelRatio: 2.0);
  }

  Future<Directory> _exportDir() async {
    try {
      final ext = await getExternalStorageDirectory();
      if (ext != null) return ext;
    } catch (_) {}
    return getApplicationDocumentsDirectory();
  }

  Future<void> _exportPng() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final image = await _capture();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final w = image.width;
      image.dispose();
      if (data == null) throw StateError('empty');
      final dir = await _exportDir();
      final file = File('${dir.path}/两三句_一页纸_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png', name: '两三句-一页纸.png')],
          subject: '给医生看的一页纸（两三句）',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已生成一页纸图片（${w}px 宽）：${file.path}')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('导出图片失败，请稍后再试')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final image = await _capture();
      final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (raw == null) throw StateError('empty');
      final pdfBytes = _MinimalPdf.fromRgba(
        raw.buffer.asUint8List(),
        image.width,
        image.height,
      );
      image.dispose();
      final dir = await _exportDir();
      final file = File('${dir.path}/两三句_一页纸_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(pdfBytes, flush: true);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf', name: '两三句-一页纸.pdf')],
          subject: '给医生看的一页纸（两三句）',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已生成一页纸 PDF：${file.path}')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('导出 PDF 失败，可改用「导出图片」')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final summary = _DoctorSummary.build(state.diaries, DateTime.now());
    final moodWord = summary.entries == 0
        ? '暂无记录'
        : (XgConstants.moodLabels[summary.avgMood.round().clamp(1, 5).toInt()] ?? '—');
    return Scaffold(
      appBar: AppBar(title: const Text('给医生看的一页纸')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Center(
                  child: RepaintBoundary(
                    key: _paperKey,
                    child: Container(
                      width: 520,
                      color: XgTheme.paperBg,
                      padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
                      child: _PaperContent(summary: summary, moodWord: moodWord),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              color: XgTheme.surface,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: XgButton(
                      label: _busy ? '处理中…' : '导出 PDF',
                      expand: true,
                      onPressed: _busy ? null : _exportPdf,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: XgButton(
                      label: '导出图片',
                      variant: XgButtonVariant.tonal,
                      expand: true,
                      icon: Icons.image_outlined,
                      onPressed: _busy ? null : _exportPng,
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

class _PaperContent extends StatelessWidget {
  final _DoctorSummary summary;
  final String moodWord;

  const _PaperContent({required this.summary, required this.moodWord});

  String _d(DateTime t) => '${t.year}年${t.month}月${t.day}日';

  @override
  Widget build(BuildContext context) {
    final body = TextStyle(
      fontSize: XgTheme.fontBodyLg,
      height: 1.6,
      color: XgTheme.paperInk,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '给医生看的一页纸',
          style: TextStyle(
            fontSize: XgTheme.fontPageTitle,
            fontWeight: FontWeight.w700,
            color: XgTheme.paperInk,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '两三句 · 本人自述记录整理 · ${_d(summary.to)}',
          style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.paperSub),
        ),
        const SizedBox(height: 20),
        _PaperSection(
          title: '记录范围',
          child: Text(
            '最近 30 天（${_d(summary.from)}–${_d(summary.to)}）：'
            '共 ${summary.entries} 篇记录，覆盖 ${summary.days} 天。',
            style: body,
          ),
        ),
        _PaperSection(
          title: '情绪总体',
          child: Text(
            summary.entries == 0
                ? '最近 30 天还没有记录。'
                : '平均心情：${summary.avgMood.toStringAsFixed(1)} / 5（偏向「$moodWord」）。\n'
                    '出现最多的情绪词：${summary.topEmotions.isEmpty ? '暂未标注' : summary.topEmotions.join('、')}。',
            style: body,
          ),
        ),
        _PaperSection(
          title: '最近 4 周记录频率',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final w in summary.weekly)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 56,
                        child: Text(w.key, style: body),
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: w.value == 0
                                ? 0.02
                                : (w.value / 7).clamp(0.05, 1.0).toDouble(),
                            child: Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: XgTheme.paperBrand.withValues(alpha: 0.75),
                                borderRadius:
                                    BorderRadius.circular(XgTheme.radiusPill),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 54,
                        child: Text('${w.value} 篇', style: body),
                      ),
                    ],
                  ),
                ),
              Text('（每周 7 天最多按满条计）', style: TextStyle(fontSize: XgTheme.fontCaption, color: XgTheme.paperSub)),
            ],
          ),
        ),
        _PaperSection(
          title: '最近自述摘录（最多 3 条，每条 ≤60 字）',
          child: summary.excerpts.isEmpty
              ? Text('暂无自述内容。', style: body)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < summary.excerpts.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text('· ${summary.excerpts[i]}', style: body),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        Container(height: 1, color: XgTheme.paperLine),
        const SizedBox(height: 10),
        Text(
          '以上为本人自述记录整理，不构成医学诊断',
          style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.paperSub),
        ),
      ],
    );
  }
}

class _PaperSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _PaperSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 16,
                decoration: BoxDecoration(
                  color: XgTheme.paperBrand,
                  borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: XgTheme.fontBodyLg,
                    fontWeight: FontWeight.w700,
                    color: XgTheme.paperInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// 手写最小单页 PDF（A4）：把纸页截图以 FlateDecode RGB 图嵌入，不引第三方 PDF 库。
class _MinimalPdf {
  static Uint8List fromRgba(Uint8List rgba, int w, int h) {
    final rgb = Uint8List(w * h * 3);
    for (var i = 0, j = 0; i < rgba.length; i += 4, j += 3) {
      rgb[j] = rgba[i];
      rgb[j + 1] = rgba[i + 1];
      rgb[j + 2] = rgba[i + 2];
    }
    final compressed = ZLibCodec().encode(rgb);
    const pw = 595.28, ph = 841.89;
    const margin = 36.0;
    final scale = (pw - margin * 2) / w;
    final dw = w * scale;
    final dh = h * scale;
    final maxH = ph - margin * 2;
    final drawH = dh > maxH ? maxH : dh;
    final drawW = dh > maxH ? dw * (maxH / dh) : dw;
    final x = (pw - drawW) / 2;
    final y = ph - margin - drawH;

    final out = BytesBuilder();
    final offsets = <int>[];
    void add(String s) => out.add(latin1.encode(s));
    add('%PDF-1.4\n');
    offsets.add(out.length);
    add('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    offsets.add(out.length);
    add('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');
    offsets.add(out.length);
    add('3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pw $ph] '
        '/Resources << /XObject << /Im0 5 0 R >> >> /Contents 4 0 R >>\nendobj\n');
    final content =
        'q\n${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} '
        '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} cm\n/Im0 Do\nQ\n';
    offsets.add(out.length);
    add('4 0 obj\n<< /Length ${content.length} >>\nstream\n$content endstream\nendobj\n');
    offsets.add(out.length);
    add('5 0 obj\n<< /Type /XObject /Subtype /Image /Width $w /Height $h '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode '
        '/Length ${compressed.length} >>\nstream\n');
    out.add(compressed);
    add('\nendstream\nendobj\n');
    final xrefPos = out.length;
    add('xref\n0 6\n0000000000 65535 f \n');
    for (final o in offsets) {
      add('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    add('trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n$xrefPos\n%%EOF\n');
    return out.toBytes();
  }
}
