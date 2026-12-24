import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// 本地每日提醒（V3 原生可靠调度）。
///
/// 由原生 AlarmManager + BroadcastReceiver 直接发布通知并自续订：
/// - 有精确闹钟权限 → setExactAndAllowWhileIdle；
/// - 无权限 → setAlarmClock（时钟闹钟可穿透 Doze，无需精确闹钟权限）；
/// - 开机/升级/时间变更自动重排，无需 App 常驻。
/// Flutter 侧仅负责请求通知权限、调用 MethodChannel 与读取诊断状态。
class NotificationService {
  NotificationService._();

  static const MethodChannel _channel =
      MethodChannel('com.xinguang.xinguang_app/reminder');
  static final FlutterLocalNotificationsPlugin _legacy =
      FlutterLocalNotificationsPlugin();
  static const int _legacyReminderId = 1001;

  static AndroidFlutterLocalNotificationsPlugin? get _androidLegacy =>
      _legacy.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    try {
      // 仅触发原生渠道重建；并清理 V2 旧版可能残留的插件定时闹钟，避免重复提醒。
      await _channel.invokeMethod<void>('status');
      await _legacy.cancel(id: _legacyReminderId);
    } catch (_) {}
  }

  static Future<bool> requestPermission() async {
    try {
      final granted = await _androidLegacy?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> areNotificationsEnabled() async {
    try {
      final map = await status();
      return map['notificationsEnabled'] as bool? ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> canScheduleExact() async {
    try {
      final map = await status();
      return map['exactAllowed'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> status() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>('status');
      return Map<String, dynamic>.from(raw ?? const {});
    } catch (_) {
      return const {};
    }
  }

  static Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<void>('openSettings');
    } catch (_) {}
  }

  /// 立即弹出一条测试提醒（与每日提醒同一渠道）。
  static Future<void> showTestNotification() async {
    await _channel.invokeMethod<void>('sendTest');
  }

  /// 返回下次触发的毫秒时间戳。
  static Future<int> scheduleDaily({
    required int hour,
    required int minute,
  }) async {
    final next = await _channel.invokeMethod<int>('schedule', {
      'hour': hour,
      'minute': minute,
    });
    return next ?? 0;
  }

  static Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
      await _legacy.cancel(id: _legacyReminderId);
    } catch (_) {}
  }
}
