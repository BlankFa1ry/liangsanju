import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 心语库与桌面小组件同步：
/// - 3000+ 条本地句子，完全离线；
/// - 按日期确定性选句，保证 APP 主屏与 Android 桌面小组件每天一致；
/// - 手动「换一句」会同步刷新桌面小组件。
class AffirmationService {
  AffirmationService._();

  static const MethodChannel _widgetChannel =
      MethodChannel('com.xinguang.xinguang_app/widget');
  static const String _prefQuote = 'xg_today_quote';
  static const String _prefDate = 'xg_today_quote_date';

  static List<String> _quotes = const [];
  static String _todayQuote = '';

  static List<String> get quotes => _quotes;
  static String get todayQuote => _todayQuote;

  static Future<void> init() async {
    final raw = await rootBundle.loadString('assets/affirmations.json');
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      _quotes = decoded.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    } else if (decoded is Map && decoded['quotes'] is List) {
      _quotes = (decoded['quotes'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    await pickDaily();
  }

  /// 同一天返回同一句；跨天自动切换并同步桌面小组件。
  static Future<String> pickDaily() async {
    if (_quotes.isEmpty) return _todayQuote;
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    final dayIndex =
        DateTime(now.year, now.month, now.day).difference(DateTime(2020)).inDays;
    final prefs = await SharedPreferences.getInstance();
    final savedDate = prefs.getString(_prefDate);
    final savedQuote = prefs.getString(_prefQuote);

    if (savedDate == dateKey && savedQuote != null && _quotes.contains(savedQuote)) {
      _todayQuote = savedQuote;
    } else {
      _todayQuote = _quotes[dayIndex.abs() % _quotes.length];
      await prefs.setString(_prefDate, dateKey);
      await prefs.setString(_prefQuote, _todayQuote);
    }
    await syncWidget(_todayQuote);
    return _todayQuote;
  }

  /// 手动换一句（排除当前句），并同步桌面小组件。
  static Future<String> nextQuote() async {
    if (_quotes.length <= 1) return _todayQuote;
    final random = Random();
    String next;
    do {
      next = _quotes[random.nextInt(_quotes.length)];
    } while (next == _todayQuote);
    _todayQuote = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefQuote, next);
    await syncWidget(next);
    return next;
  }

  static Future<void> syncWidget(String quote) async {
    try {
      await _widgetChannel.invokeMethod<void>('updateQuote', {'quote': quote});
    } catch (_) {
      // 桌面小组件未安装或通道不可用时静默忽略，不影响 APP 主功能。
    }
  }
}
