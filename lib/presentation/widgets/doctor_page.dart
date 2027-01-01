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
import 'xg_page.dart';

import 'xg_toast.dart';
/// P2 · 洞察页底部入口卡：「给医生看的一页纸」。
/// V1.1.1：改为与全站一致的玻璃卡 + 图标瓦片，去掉纸页折角小三角和扁平白底。
class DoctorOnePageEntryCard extends StatefulWidget {
  const DoctorOnePageEntryCard({super.key});

  @override
  State<DoctorOnePageEntryCard> createState() => _DoctorOnePageEntryCardState();
}

class _DoctorOnePageEntryCardState extends State<DoctorOnePageEntryCard> {
  final GlobalKey _key = GlobalKey();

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
    Theme.of(context);
    return XgCard(
      key: _key,
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: _open,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: XgTheme.tileSkyBg,
              borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
            ),
            child: Icon(Icons.description_outlined,
                size: 21, color: XgTheme.tileSkyFg),
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 3),
                Text(
                  '把最近的状态整理成一页，可导出 PDF / 图片',
                  style: TextStyle(
                    fontSize: XgTheme.fontLabel,
                    height: 1.4,
                    color: XgTheme.textSub,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: XgTheme.textSub),
        ],
      ),
    );
  }
}

/// 一页纸数据快照：全部来自本地日记，最近 30 天，脱敏（无精确时间、无账号信息）。
class _DoctorSummary {
  final DateTime from;
  final DateTime to;
  final int entries;
  final int days;
  final double avgMood;
  final List<String> topEmotions;
  final List<({String label, int count})> emotionCounts;
  final List<double> moodTrend;
  final List<MapEntry<String, int>> weekly;
  final List<String> excerpts;

  const _DoctorSummary({
    required this.from,
    required this.to,
    required this.entries,
    required this.days,
    required this.avgMood,
    required this.topEmotions,
    required this.emotionCounts,
    required this.moodTrend,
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
    final topWithCounts = sortedEmotions
        .take(4)
        .map((e) => (label: EmotionCatalog.labelOf(e.key), count: e.value))
        .toList();
    final trend = recent
        .take(12)
        .toList()
        .reversed
        .map((dynamic d) => (d.moodScore as int).toDouble())
        .toList();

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
      emotionCounts: topWithCounts,
      moodTrend: trend,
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
        showXgToast(context, '已生成一页纸图片（${w}px 宽）：${file.path}');
      }
    } catch (_) {
      if (mounted) {
        showXgToast(context, '导出图片失败，请稍后再试', error: true);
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
        showXgToast(context, '已生成一页纸 PDF：${file.path}');
      }
    } catch (_) {
      if (mounted) {
        showXgToast(context, '导出 PDF 失败，可改用「导出图片」', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final state = context.watch<AppState>();
    final summary = _DoctorSummary.build(state.diaries, DateTime.now());
    final moodWord = summary.entries == 0
        ? '暂无记录'
        : (XgConstants.moodLabels[summary.avgMood.round().clamp(1, 5).toInt()] ?? '—');
    return XgBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('给医生看的一页纸')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: XgMotion.listPhysics,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: Center(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(XgTheme.radiusCard),
                        boxShadow: [
                          BoxShadow(
                            color: XgTheme.cardShadow,
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(XgTheme.radiusCard),
                        child: RepaintBoundary(
                          key: _paperKey,
                          child: Container(
                            width: 520,
                            color: XgTheme.paperBg,
                            padding:
                                const EdgeInsets.fromLTRB(28, 28, 28, 24),
                            child: _PaperContent(
                              summary: summary,
                              moodWord: moodWord,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: XgTheme.sheetBg,
                  border: Border(
                    top: BorderSide(color: XgTheme.cardStroke, width: 1),
                  ),
                ),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: XgButton(
                      label: _busy ? '处理中…' : '导出 PDF',
                      variant: XgButtonVariant.tonal,
                      icon: Icons.picture_as_pdf_outlined,
                      expand: true,
                      height: 44,
                      onPressed: _busy ? null : _exportPdf,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: XgButton(
                      label: '导出图片',
                      variant: XgButtonVariant.ghost,
                      expand: true,
                      height: 44,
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
      fontSize: XgTheme.fontBody,
      height: 1.65,
      color: XgTheme.paperInk,
    );
    final avgLabel = summary.entries == 0
        ? '—'
        : summary.avgMood.toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: XgTheme.paperBrand.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(XgTheme.radiusPill),
                border: Border.all(
                  color: XgTheme.paperBrand.withValues(alpha: 0.18),
                ),
              ),
              child: Text(
                '两三句 · 状态自述',
                style: TextStyle(
                  fontSize: XgTheme.fontCaption,
                  fontWeight: FontWeight.w700,
                  color: XgTheme.paperBrand,
                ),
              ),
            ),
            const Spacer(),
            Text(
              _d(summary.to),
              style: TextStyle(
                fontSize: XgTheme.fontCaption,
                color: XgTheme.paperSub,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '最近状态一页纸',
          style: TextStyle(
            fontSize: XgTheme.fontPageTitle,
            fontWeight: FontWeight.w800,
            color: XgTheme.paperInk,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '给医生看的情绪与记录摘要 · 最近 30 天 · 本人自述整理',
          style: TextStyle(
            fontSize: XgTheme.fontLabel,
            height: 1.45,
            color: XgTheme.paperSub,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _PaperStat(value: '${summary.entries}', label: '记录篇数'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PaperStat(value: '${summary.days} 天', label: '覆盖天数'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PaperStat(
                value: avgLabel,
                label: summary.entries == 0 ? '平均心情' : '平均心情 · $moodWord',
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _PaperSection(
          title: '情绪整体趋势',
          trailing: summary.moodTrend.isEmpty
              ? null
              : '最近 ${summary.moodTrend.length} 篇 · 越高越松弛',
          child: summary.moodTrend.isEmpty
              ? Text('最近 30 天还没有记录。', style: body)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 96,
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                      decoration: BoxDecoration(
                        color: XgTheme.paperBrand.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                      ),
                      child: CustomPaint(
                        painter: _MiniTrendPainter(
                          points: summary.moodTrend,
                          line: XgTheme.paperBrand,
                          fill: XgTheme.paperBrand.withValues(alpha: 0.12),
                          grid: XgTheme.paperLine,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '平均心情 $avgLabel / 5，整体偏向「$moodWord」。',
                      style: body,
                    ),
                  ],
                ),
        ),
        _PaperSection(
          title: '常出现的感受',
          child: summary.emotionCounts.isEmpty
              ? Text('暂未标注情绪词。', style: body)
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in summary.emotionCounts)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: XgTheme.paperBrand.withValues(alpha: 0.08),
                          borderRadius:
                              BorderRadius.circular(XgTheme.radiusPill),
                          border: Border.all(
                            color: XgTheme.paperBrand.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: XgTheme.paperBrand,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${e.label} · ${e.count} 次',
                              style: TextStyle(
                                fontSize: XgTheme.fontBodySm,
                                fontWeight: FontWeight.w600,
                                color: XgTheme.paperInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        _PaperSection(
          title: '最近 4 周记录频率',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final w in summary.weekly)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 54,
                        child: Text(
                          w.key,
                          style: TextStyle(
                            fontSize: XgTheme.fontBodySm,
                            fontWeight: FontWeight.w600,
                            color: XgTheme.paperInk,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius:
                              BorderRadius.circular(XgTheme.radiusPill),
                          child: Container(
                            height: 9,
                            color: XgTheme.paperLine.withValues(alpha: 0.55),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: w.value == 0
                                    ? 0.02
                                    : (w.value / 7).clamp(0.06, 1.0).toDouble(),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: XgTheme.paperBrand
                                        .withValues(alpha: 0.78),
                                    borderRadius: BorderRadius.circular(
                                        XgTheme.radiusPill),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 42,
                        child: Text(
                          '${w.value} 篇',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: XgTheme.fontLabel,
                            color: XgTheme.paperSub,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                '每周 7 天最多按满条计',
                style: TextStyle(
                  fontSize: XgTheme.fontCaption,
                  color: XgTheme.paperSub,
                ),
              ),
            ],
          ),
        ),
        _PaperSection(
          title: '最近自述摘录',
          trailing: '最多 3 条 · 每条 ≤60 字',
          child: summary.excerpts.isEmpty
              ? Text('暂无自述内容。', style: body)
              : Column(
                  children: [
                    for (var i = 0; i < summary.excerpts.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          decoration: BoxDecoration(
                            color: XgTheme.paperLine.withValues(alpha: 0.30),
                            borderRadius:
                                BorderRadius.circular(XgTheme.radiusSmall),
                            border: Border(
                              left: BorderSide(
                                color: XgTheme.paperBrand
                                    .withValues(alpha: 0.55),
                                width: 2.5,
                              ),
                            ),
                          ),
                          child: Text(
                            summary.excerpts[i],
                            style: TextStyle(
                              fontSize: XgTheme.fontBodySm,
                              height: 1.6,
                              color: XgTheme.paperInk,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 2),
        Container(height: 1, color: XgTheme.paperLine),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(Icons.lock_outline_rounded,
                size: 13, color: XgTheme.paperSub),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '以上为本人自述记录整理，不构成医学诊断；数据仅保存在本机。',
                style: TextStyle(
                  fontSize: XgTheme.fontCaption,
                  height: 1.5,
                  color: XgTheme.paperSub,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PaperStat extends StatelessWidget {
  final String value;
  final String label;

  const _PaperStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: XgTheme.paperBrand.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(XgTheme.radiusButton),
        border: Border.all(
          color: XgTheme.paperBrand.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: XgTheme.fontSectionTitle,
              fontWeight: FontWeight.w800,
              color: XgTheme.paperBrand,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: XgTheme.fontCaption,
              color: XgTheme.paperSub,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaperSection extends StatelessWidget {
  final String title;
  final String? trailing;
  final Widget child;

  const _PaperSection({
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 3,
                height: 15,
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
                    fontSize: XgTheme.fontBody,
                    fontWeight: FontWeight.w700,
                    color: XgTheme.paperInk,
                  ),
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: TextStyle(
                    fontSize: XgTheme.fontCaption,
                    color: XgTheme.paperSub,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          child,
        ],
      ),
    );
  }
}

class _MiniTrendPainter extends CustomPainter {
  final List<double> points;
  final Color line;
  final Color fill;
  final Color grid;

  const _MiniTrendPainter({
    required this.points,
    required this.line,
    required this.fill,
    required this.grid,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (points.isEmpty) return;
    double xAt(int i) =>
        points.length == 1 ? size.width / 2 : size.width * i / (points.length - 1);
    double yAt(double mood) {
      final t = ((mood - 1) / 4).clamp(0.0, 1.0);
      return size.height - 6 - t * (size.height - 12);
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = Offset(xAt(i), yAt(points[i]));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        final prev = Offset(xAt(i - 1), yAt(points[i - 1]));
        final mid = Offset((prev.dx + p.dx) / 2, (prev.dy + p.dy) / 2);
        path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
      }
    }
    final last = Offset(xAt(points.length - 1), yAt(points.last));
    path.lineTo(last.dx, last.dy);

    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < points.length; i++) {
      final p = Offset(xAt(i), yAt(points[i]));
      canvas.drawCircle(p, 3.2, Paint()..color = line);
      canvas.drawCircle(p, 1.4, Paint()..color = fill);
    }
    canvas.drawCircle(last, 4.4, Paint()..color = line.withValues(alpha: 0.18));
    canvas.drawCircle(last, 3.0, Paint()..color = line);
  }

  @override
  bool shouldRepaint(covariant _MiniTrendPainter old) =>
      old.points != points || old.line != line;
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
