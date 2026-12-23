import 'dart:typed_data' show Int64List;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// 本地每日提醒（纯本机调度，不依赖服务端）。
///
/// V2.1 修复要点：
/// 1. 通知渠道由 Importance.low 升级为 defaultImportance，并先删除旧渠道再重建，
///    解决 Android 13+ 与国产 ROM 将低重要性通知静默折叠导致「不生效」的问题；
/// 2. 时区以设备本地为准，失败才回退 Asia/Shanghai，避免初始化异常中断 App；
/// 3. 精确闹钟权限可用时采用 exactAllowWhileIdle，否则自动降级 inexact；
/// 4. 提供 showTestNotification() 供设置页即时自检。
class NotificationService {
  NotificationService._();
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String channelId = 'xinguang_daily_reminder';
  static const int reminderId = 1001;
  static const int testNotificationId = 1002;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      final localName = DateTime.now().timeZoneName;
      try {
        tz.setLocalLocation(tz.getLocation(localName));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
      }
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(
        settings: const InitializationSettings(android: androidSettings),
      );

      // 先删除旧渠道再重建，确保旧版本安装的 low importance 渠道被覆盖。
      await _android?.deleteNotificationChannel(channelId: channelId);
      const channel = AndroidNotificationChannel(
        channelId,
        '心光提醒',
        description: '每天温柔提醒你记录此刻的心情',
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: true,
      );
      await _android?.createNotificationChannel(channel);
    } catch (_) {
      // 通知初始化失败不得阻断本地日记读取与主界面渲染。
    }
  }

  /// Android 13+ 需要运行时通知权限。
  static Future<bool> requestPermission() async {
    try {
      final granted = await _android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> areNotificationsEnabled() async {
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> canScheduleExact() async {
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openSettings() async {
    try {
      await _android?.openAppNotificationSettings();
    } catch (_) {}
  }

  /// 立即弹出一条测试提醒，用于验证通知权限与渠道是否生效。
  static Future<void> showTestNotification() async {
    await _plugin.show(
      id: testNotificationId,
      title: '心光 · 提醒测试',
      body: '这是一条温柔的测试提醒，每天此时见。',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          '心光提醒',
          channelDescription: '每天温柔提醒你记录此刻的心情',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: false,
          category: AndroidNotificationCategory.reminder,
        ),
      ),
    );
  }

  static Future<void> scheduleDaily({
    required int hour,
    required int minute,
  }) async {
    await _plugin.cancel(id: reminderId);
    final now = DateTime.now();
    var scheduled = DateTime(now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    final exact = await canScheduleExact();
    await _plugin.zonedSchedule(
      id: reminderId,
      title: '心光 · 今日心情',
      body: '花三分钟，写下此刻的自己吧。',
      scheduledDate: tz.TZDateTime.from(scheduled, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          '心光提醒',
          channelDescription: '每天温柔提醒你记录此刻的心情',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: false,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 120, 200, 120]),
          category: AndroidNotificationCategory.reminder,
          onlyAlertOnce: true,
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancel() async {
    await _plugin.cancel(id: reminderId);
  }
}
