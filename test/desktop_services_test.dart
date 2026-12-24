import 'package:flutter_test/flutter_test.dart';

import 'package:xinguang_app/data/notification_service.dart';
import 'package:xinguang_app/data/widget_style_service.dart';

/// PC 端可复现的服务层回归：不依赖 Android 原生插件，
/// 用于验证提醒状态机与小组件样式切换在桌面环境下的行为。
void main() {
  group('PC 端提醒服务降级', () {
    test('开启后返回下一次触发时间，关闭后状态复位', () async {
      final next = await NotificationService.scheduleDaily(
        hour: 21,
        minute: 0,
      );
      expect(next, greaterThan(0));

      final status = await NotificationService.status();
      expect(status['enabled'], isTrue);
      expect(status['hour'], 21);
      expect(status['minute'], 0);
      expect(status['nextTrigger'], next);
      expect(await NotificationService.areNotificationsEnabled(), isTrue);
      expect(await NotificationService.canScheduleExact(), isTrue);
      expect(await NotificationService.isBatteryOptimizationIgnored(), isTrue);

      await NotificationService.cancel();
      final after = await NotificationService.status();
      expect(after['enabled'], isFalse);
      expect(after['nextTrigger'], 0);
    });

    test('权限申请在 PC 端不抛异常且返回 true', () async {
      expect(await NotificationService.requestPermission(), isTrue);
      await NotificationService.openSettings();
      await NotificationService.showTestNotification();
      expect(await NotificationService.openExactAlarmSettings(), isFalse);
      expect(await NotificationService.openBatteryOptimizationSettings(), isFalse);
    });
  });

  group('PC 端小组件样式服务', () {
    test('两种样式可往返切换并持久化', () async {
      expect(await WidgetStyleService.current(), WidgetStyleService.glass);
      expect(
        await WidgetStyleService.setStyle(WidgetStyleService.clean),
        WidgetStyleService.clean,
      );
      expect(await WidgetStyleService.current(), WidgetStyleService.clean);
      expect(
        await WidgetStyleService.setStyle(WidgetStyleService.glass),
        WidgetStyleService.glass,
      );
      expect(await WidgetStyleService.current(), WidgetStyleService.glass);
    });
  });
}
