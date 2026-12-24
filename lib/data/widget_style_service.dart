import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// 桌面小组件样式配置（与原生 XinguangWidgetPrefs 同步）。
/// - glass：单张圆角壁纸折射模糊位图（无叠加框）
/// - clean：完全透明融合系统桌面，文字亮度随壁纸自适应（荣耀 MagicOS 推荐）
class WidgetStyleService {
  WidgetStyleService._();

  static const MethodChannel _channel =
      MethodChannel('com.xinguang.xinguang_app/widget');
  static const String glass = 'glass';
  static const String clean = 'clean';

  static String _desktopStyle = glass;

  static Future<String> current() async {
    if (!Platform.isAndroid) return _desktopStyle;
    try {
      final raw = await _channel.invokeMethod<String>('getStyle');
      return raw == clean ? clean : glass;
    } catch (_) {
      return glass;
    }
  }

  static Future<String> setStyle(String style) async {
    final safe = style == clean ? clean : glass;
    if (!Platform.isAndroid) {
      _desktopStyle = safe;
      return safe;
    }
    try {
      final raw = await _channel.invokeMethod<String>('setStyle', {'style': safe});
      return raw == clean ? clean : glass;
    } catch (_) {
      return safe;
    }
  }
}
