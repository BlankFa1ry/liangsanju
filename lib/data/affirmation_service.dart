import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/quote_selector.dart';
import 'quote_favorites.dart';

/// 心语库与桌面小组件同步（V3.4）：
/// - 3829 条本地句子，完全离线；
/// - APP 主屏按「当日确定性 + 每 3 天一次用户自有心语」选句；
/// - 桌面组件由原生侧独立按「当天日期 + 组件 ID」伪随机选句，强制排除主屏今日句，
///   并混入用户从笔记设为心语的句子；APP 只同步 app_quote 与 personal_quotes，
///   不再覆盖桌面组件内容；
/// - 支持收藏与固定句（固定仅作用于主屏），手动「换一句」同步刷新桌面上下文。
class AffirmationService {
  AffirmationService._();

  static const MethodChannel _widgetChannel =
      MethodChannel('com.xinguang.xinguang_app/widget');
  static const String _prefQuote = 'xg_today_quote';
  static const String _prefDate = 'xg_today_quote_date';

  static List<String> _quotes = const [];
  static List<String> _personalQuotes = const [];
  static String _todayQuote = '';
  static String? _pinnedQuote;

  static List<String> get quotes => _quotes;
  static List<String> get personalQuotes => _personalQuotes;
  static String get todayQuote => _todayQuote;
  static String? get pinnedQuote => _pinnedQuote;

  /// 与 XinguangWidgetProvider.basePool 一致的短句池（<=28 字，至少 100 条时启用）。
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

  /// 用户从笔记设为心语的句子变化时调用，同步桌面组件随机池并校准主屏。
  static Future<void> setPersonalQuotes(List<String> quotes) async {
    _personalQuotes = quotes
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.length <= 48)
        .toList();
    // 仅当主屏当前句是被移除的自有心语时才重选，避免覆盖用户手动「换一句」。
    final stillValid = _quotes.contains(_todayQuote) ||
        _personalQuotes.contains(_todayQuote);
    if (_todayQuote.isNotEmpty && !stillValid) {
      await pickDaily();
    } else {
      await syncWidget(_todayQuote);
    }
  }

  /// 同一天返回同一句；固定句优先；跨天自动切换并同步桌面上下文。
  static Future<String> pickDaily() async {
    final source = pool;
    if (source.isEmpty && _personalQuotes.isEmpty) return _todayQuote;
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    final dayIndex = now.difference(DateTime(2020, 1, 1)).inDays;
    final prefs = await SharedPreferences.getInstance();
    final savedDate = prefs.getString(_prefDate);
    final savedQuote = prefs.getString(_prefQuote);

    if (_pinnedQuote != null &&
        (_quotes.contains(_pinnedQuote) ||
            _personalQuotes.contains(_pinnedQuote))) {
      _todayQuote = _pinnedQuote!;
      await prefs.setString(_prefDate, dateKey);
      await prefs.setString(_prefQuote, _todayQuote);
    } else if (savedDate == dateKey &&
        savedQuote != null &&
        (source.contains(savedQuote) ||
            _personalQuotes.contains(savedQuote))) {
      _todayQuote = savedQuote;
    } else {
      _todayQuote = QuoteSelector.daily(
        dayIndex: dayIndex,
        basePool: source,
        personalQuotes: _personalQuotes,
      );
      await prefs.setString(_prefDate, dateKey);
      await prefs.setString(_prefQuote, _todayQuote);
    }
    await syncWidget(_todayQuote);
    return _todayQuote;
  }

  /// 手动换一句（排除当前句）；若此前设置了固定句则自动解除固定。
  static Future<String> nextQuote() async {
    final source = pool;
    if (source.length + _personalQuotes.length <= 1) return _todayQuote;
    _todayQuote = QuoteSelector.next(
      basePool: source,
      personalQuotes: _personalQuotes,
      current: _todayQuote,
    );
    if (_pinnedQuote != null) {
      _pinnedQuote = null;
      await QuoteFavorites.setPinned(null);
    }
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefDate, '${now.year}-${now.month}-${now.day}');
    await prefs.setString(_prefQuote, _todayQuote);
    await syncWidget(_todayQuote);
    return _todayQuote;
  }

  /// 设置/取消固定句（来自收藏夹或自有心语），仅改变 APP 主屏显示。
  static Future<String> pinQuote(String? quote) async {
    final q = quote?.trim();
    _pinnedQuote = (q == null || q.isEmpty) ? null : q;
    await QuoteFavorites.setPinned(_pinnedQuote);
    if (_pinnedQuote != null &&
        (_quotes.contains(_pinnedQuote) ||
            _personalQuotes.contains(_pinnedQuote))) {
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

  /// 只写入主屏今日句与用户自有心语池，不覆盖桌面组件的独立每日句。
  static Future<void> syncWidget(String appQuote) async {
    try {
      await _widgetChannel.invokeMethod<void>('updateQuote', {
        'app_quote': appQuote,
        'personal_quotes': _personalQuotes,
      });
    } catch (_) {
      // 桌面小组件未安装或通道不可用时静默忽略，不影响 APP 主功能。
    }
  }
}
