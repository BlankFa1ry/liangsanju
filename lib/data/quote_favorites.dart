import 'package:shared_preferences/shared_preferences.dart';

/// 心语收藏与固定句（V3.2）。
/// - 收藏列表与固定句均保存在本机 SharedPreferences，无账号、无云端；
/// - 收藏仅保存句子本身（最多 200 条），不依赖心语库下标，升级不串行；
/// - 固定句生效时 APP 主屏与桌面组件显示同一句，取消后恢复每日一句。
class QuoteFavorites {
  QuoteFavorites._();

  static const String _keyFavorites = 'xg_quote_favorites';
  static const String _keyPinned = 'xg_quote_pinned';
  static const int maxFavorites = 200;

  static List<String> _items = const [];
  static String? _pinned;

  static List<String> get items => _items;
  static String? get pinned => _pinned;
  static bool isFavorite(String quote) => _items.contains(quote);

  /// 纯逻辑：切换收藏，超上限时移除最早收藏的一条。
  static List<String> toggleIn(List<String> current, String quote) {
    final next = List<String>.from(current);
    if (next.contains(quote)) {
      next.remove(quote);
    } else {
      if (next.length >= maxFavorites) {
        next.removeAt(0);
      }
      next.add(quote);
    }
    return next;
  }

  static Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _items = (prefs.getStringList(_keyFavorites) ?? const [])
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      _pinned = prefs.getString(_keyPinned);
    } catch (_) {
      // 存储不可用时保持空态，不影响主流程
    }
    return _items;
  }

  static Future<List<String>> toggle(String quote) async {
    final q = quote.trim();
    if (q.isEmpty) return _items;
    _items = toggleIn(_items, q);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_keyFavorites, _items);
      // 取消收藏时同步解除固定，避免出现「已固定的句不在收藏夹」的割裂状态
      if (!_items.contains(q) && _pinned == q) {
        _pinned = null;
        await prefs.remove(_keyPinned);
      }
    } catch (_) {}
    return _items;
  }

  static Future<String?> loadPinned() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _pinned = prefs.getString(_keyPinned);
    } catch (_) {}
    return _pinned;
  }

  static Future<String?> setPinned(String? quote) async {
    final q = quote?.trim();
    _pinned = (q == null || q.isEmpty) ? null : q;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_pinned == null) {
        await prefs.remove(_keyPinned);
      } else {
        await prefs.setString(_keyPinned, _pinned!);
      }
    } catch (_) {}
    return _pinned;
  }
}
