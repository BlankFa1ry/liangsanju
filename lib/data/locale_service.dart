import 'dart:ui' show Locale;

import 'package:shared_preferences/shared_preferences.dart';

/// 界面语言与地区配置（V3.3）。
///
/// 产品边界：当前 APP 的界面文案、25 个日常情绪词、3829 条心语与本地情绪词典
/// 均为简体中文语料，不提供「可切换但无翻译」的假多语言开关。
/// 此处统一收口 Locale 绑定与持久化，后续补齐翻译资源后可直接扩展 supported。
class LocaleService {
  LocaleService._();

  static const String prefKey = 'xg_locale';
  static const String zhCN = 'zh_CN';
  static const Locale fallback = Locale('zh', 'CN');

  /// 当前内置语言清单；新增语言时在此追加并补齐对应 .arb 文案与词库。
  static const List<Locale> supported = [fallback];

  static Locale _current = fallback;

  static Locale get current => _current;
  static String get currentLabel => '简体中文';

  static Future<Locale> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(prefKey) ?? zhCN;
      _current = supported.firstWhere(
        (locale) => locale.toString() == saved,
        orElse: () => fallback,
      );
    } catch (_) {
      _current = fallback;
    }
    return _current;
  }
}
