import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quote_favorites.dart';

/// 心语库与桌面小组件同步：
/// - 3829 条本地句子，完全离线；
/// - 与 Android 原生组件共用「短句池 + 2020-01-01 起的距今天数」确定性选句，
///   保证 APP 主屏与桌面组件每天显示同一句；
/// - 支持收藏与固定句，手动「换一句」同步刷新桌面小组件。
class AffirmationService {
  AffirmationService._();

  static const MethodChannel _widgetChannel =
      MethodChannel('com.xinguang.xinguang_app/widget');
  static const String _prefQuote = 'xg_today_quote';
  static const String _prefDate = 'xg_today_quote_date';

  static List<String> _quotes = const [];
  static String _todayQuote = '';
  static String? _pinnedQuote;

  static List<String> get quotes => _quotes;
  static String get todayQuote => _todayQuote;
  static String? get pinnedQuote => _pinnedQuote;

  /// 与 XinguangWidgetProvider.dailyQuote 一致的短句池（<=28 字，至少 100 条时启用）。
  static List<String> get pool {
    final short = _quotes.where((e) => e.length <= 28).toList();
    return short.length >= 100 ? short : _quotes;
  }

  static Future<void> init() async {
    final raw = await rootBundle.loadString('assets/affirmations.json');
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      _quotes = decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (decoded is Map && decoded['quotes'] is List) {
      _quotes = (decoded['quotes'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    _pinnedQuote = await QuoteFavorites.loadPinned();
    await pickDaily();
  }

  /// 同一天返回同一句；固定句优先；跨天自动切换并同步桌面小组件。
  static Future<String> pickDaily() async {
    final source = pool;
    if (source.isEmpty) return _todayQuote;
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    final dayIndex = now
        .difference(DateTime(2020, 1, 1))
        .inDays;
    final prefs = await SharedPreferences.getInstance();
    final savedDate = prefs.getString(_prefDate);
    final savedQuote = prefs.getString(_prefQuote);

    if (_pinnedQuote != null && _quotes.contains(_pinnedQuote)) {
      _todayQuote = _pinnedQuote!;
      await prefs.setString(_prefDate, dateKey);
      await prefs.setString(_prefQuote, _todayQuote);
    } else if (savedDate == dateKey &&
        savedQuote != null &&
        source.contains(savedQuote)) {
      _todayQuote = savedQuote;
    } else {
      _todayQuote = source[dayIndex.abs() % source.length];
      await prefs.setString(_prefDate, dateKey);
      await prefs.setString(_prefQuote, _todayQuote);
    }
    await syncWidget(_todayQuote);
    return _todayQuote;
  }

  /// 手动换一句（排除当前句）；若此前设置了固定句则自动解除固定。
  static Future<String> nextQuote() async {
    final source = pool;
    if (source.length <= 1) return _todayQuote;
    final random = Random();
    String next;
    do {
      next = source[random.nextInt(source.length)];
    } while (next == _todayQuote);
    _todayQuote = next;
    if (_pinnedQuote != null) {
      _pinnedQuote = null;
      await QuoteFavorites.setPinned(null);
    }
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefDate, '${now.year}-${now.month}-${now.day}');
    await prefs.setString(_prefQuote, next);
    await syncWidget(next);
    return next;
  }

  /// 设置/取消固定句（来自收藏夹），同步主屏与桌面组件。
  static Future<String> pinQuote(String? quote) async {
    final q = quote?.trim();
    _pinnedQuote = (q == null || q.isEmpty) ? null : q;
    await QuoteFavorites.setPinned(_pinnedQuote);
    if (_pinnedQuote != null && _quotes.contains(_pinnedQuote)) {
      _todayQuote = _pinnedQuote!;
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefDate, '${now.year}-${now.month}-${now.day}');
      await prefs.setString(_prefQuote, _todayQuote);
      await syncWidget(_todayQuote);
    } else {
      _pinnedQuote = null;
      await pickDaily();
    }
    return _todayQuote;
  }

  static Future<void> syncWidget(String quote) async {
    try {
      await _widgetChannel.invokeMethod<void>('updateQuote', {'quote': quote});
    } catch (_) {
      // 桌面小组件未安装或通道不可用时静默忽略，不影响 APP 主功能。
    }
  }
}
