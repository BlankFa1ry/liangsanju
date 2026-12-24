import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// 本地每日提醒（V3.1 原生可靠调度 + 权限诊断）。
///
/// 由原生 AlarmManager + BroadcastReceiver 直接发布通知并自续订：
/// - 有精确闹钟权限 → setExactAndAllowWhileIdle；
/// - 无权限 → setAlarmClock（时钟闹钟可穿透 Doze，无需精确闹钟权限）；
/// - 开机/升级/时间变更自动重排，无需 App 常驻。
/// Flutter 侧负责请求通知权限、调用 MethodChannel、读取诊断状态；
/// 在 Windows / 测试环境下自动降级为内存状态，不会抛异常阻断 UI。
class NotificationService {
  NotificationService._();

  static const MethodChannel _channel =
      MethodChannel('com.xinguang.xinguang_app/reminder');
  static final FlutterLocalNotificationsPlugin _legacy =
      FlutterLocalNotificationsPlugin();
  static const int _legacyReminderId = 1001;

  static bool get _isAndroid => Platform.isAndroid;

  static AndroidFlutterLocalNotificationsPlugin? get _androidLegacy =>
      _legacy.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// 桌面/测试环境的降级状态，便于 PC 端验证提醒开关交互。
  static Map<String, dynamic> _desktopStatus = const {
    'enabled': false,
    'hour': 21,
    'minute': 0,
    'nextTrigger': 0,
    'exactAllowed': true,
    'notificationsEnabled': true,
    'batteryOptimizationIgnored': true,
    'channelImportance': 4,
  };

  static Future<void> init() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('status');
      await _legacy.cancel(id: _legacyReminderId);
    } catch (_) {}
  }

  /// 申请通知权限；已授予时直接返回 true，避免重复弹窗。
  static Future<bool> requestPermission() async {
    if (!_isAndroid) return true;
    try {
      final current = await status();
      if (current['notificationsEnabled'] == true) return true;
      final granted = await _androidLegacy?.requestNotificationsPermission();
      if (granted == true) return true;
      // 权限弹窗被拒或已勾选「不再询问」时再查一次系统状态，避免误判
      final after = await status();
      return after['notificationsEnabled'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> areNotificationsEnabled() async {
    final map = await status();
    return map['notificationsEnabled'] as bool? ?? true;
  }

  static Future<bool> canScheduleExact() async {
    final map = await status();
    return map['exactAllowed'] as bool? ?? false;
  }

  static Future<bool> isBatteryOptimizationIgnored() async {
    final map = await status();
    return map['batteryOptimizationIgnored'] as bool? ?? true;
  }

  static Future<Map<String, dynamic>> status() async {
    if (!_isAndroid) return Map<String, dynamic>.from(_desktopStatus);
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>('status');
      return Map<String, dynamic>.from(raw ?? const {});
    } catch (_) {
      return const {};
    }
  }

  static Future<void> openSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openSettings');
    } catch (_) {}
  }

  static Future<bool> openExactAlarmSettings() async {
    if (!_isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openExactAlarmSettings');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openBatteryOptimizationSettings() async {
    if (!_isAndroid) return false;
    try {
      final ok =
          await _channel.invokeMethod<bool>('openBatteryOptimizationSettings');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 立即弹出一条测试提醒（与每日提醒同一渠道）。
  static Future<void> showTestNotification() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('sendTest');
    } catch (_) {}
  }

  /// 返回下次触发的毫秒时间戳。
  static Future<int> scheduleDaily({
    required int hour,
    required int minute,
  }) async {
    if (!_isAndroid) {
      final now = DateTime.now();
      var next = DateTime(now.year, now.month, now.day, hour, minute);
      if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
      _desktopStatus = Map<String, dynamic>.from(_desktopStatus)
        ..['enabled'] = true
        ..['hour'] = hour
        ..['minute'] = minute
        ..['nextTrigger'] = next.millisecondsSinceEpoch;
      return next.millisecondsSinceEpoch;
    }
    try {
      final next = await _channel.invokeMethod<int>('schedule', {
        'hour': hour,
        'minute': minute,
      });
      return next ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> cancel() async {
    if (!_isAndroid) {
      _desktopStatus = Map<String, dynamic>.from(_desktopStatus)
        ..['enabled'] = false
        ..['nextTrigger'] = 0;
      return;
    }
    try {
      await _channel.invokeMethod<void>('cancel');
      await _legacy.cancel(id: _legacyReminderId);
    } catch (_) {}
  }
}
