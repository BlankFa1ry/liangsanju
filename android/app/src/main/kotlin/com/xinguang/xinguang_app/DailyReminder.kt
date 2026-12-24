package com.xinguang.xinguang_app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import java.util.Calendar

/**
 * 原生可靠每日提醒调度器。
 *
 * 为何不直接使用 flutter_local_notifications 的 zonedSchedule：
 * - Android 12+ 未授予「精确闹钟」权限时，插件降级到 inexact 闹钟，
 *   夜间 Doze / 国产 ROM 电池优化下可能被延迟数小时甚至整夜不触发；
 * - 本实现优先 setExactAndAllowWhileIdle；无精确闹钟权限时改用 setAlarmClock
 *   （系统时钟闹钟，不受精确闹钟权限与 Doze 限制）；
 * - 通知由原生 BroadcastReceiver 直接发布，并在触发后自行续订次日闹钟，
 *   不依赖 Flutter 进程常驻；开机/时间变更/应用升级时自动重排。
 */
object DailyReminder {
    const val CHANNEL_ID = "xinguang_daily_reminder"
    const val ACTION_DAILY = "com.xinguang.xinguang_app.DAILY_REMINDER"
    const val ACTION_TEST = "com.xinguang.xinguang_app.TEST_REMINDER"
    const val PREF_NAME = "XinguangReminderPrefs"
    const val KEY_ENABLED = "enabled"
    const val KEY_HOUR = "hour"
    const val KEY_MINUTE = "minute"
    const val KEY_NEXT_TRIGGER = "next_trigger"
    const val NOTIFICATION_ID = 1001
    private const val REQUEST_CODE = 2001

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)

    private fun alarmManager(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun notificationManager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun pendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, DailyReminderReceiver::class.java)
            .setAction(ACTION_DAILY)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
    }

    /** 删除旧渠道并以高重要性重建，确保不被 Android 13+ / 国产 ROM 静默折叠。 */
    fun ensureChannel(context: Context) {
        val manager = notificationManager(context)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                manager.deleteNotificationChannel(CHANNEL_ID)
            } catch (_: Exception) {
            }
            val channel = NotificationChannel(
                CHANNEL_ID,
                "心光提醒",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "每天温柔提醒你记录此刻的心情"
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 120, 200, 120)
                setSound(null, null)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }
    }

    fun canScheduleExact(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                alarmManager(context).canScheduleExactAlarms()
            } catch (_: Exception) {
                false
            }
        } else {
            true
        }
    }

    fun notificationsEnabled(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) return false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = notificationManager(context).getNotificationChannel(CHANNEL_ID)
            if (channel != null && channel.importance == NotificationManager.IMPORTANCE_NONE) {
                return false
            }
        }
        return try {
            Settings.Secure.getInt(context.contentResolver, "notification_enabled", 1) != 0
        } catch (_: Exception) {
            true
        }
    }

    /** 保存设置并排定下一次提醒，返回下次触发的毫秒时间戳。 */
    fun schedule(context: Context, hour: Int, minute: Int): Long {
        val h = hour.coerceIn(0, 23)
        val m = minute.coerceIn(0, 59)
        ensureChannel(context)
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, true)
            .putInt(KEY_HOUR, h)
            .putInt(KEY_MINUTE, m)
            .apply()

        val now = System.currentTimeMillis()
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, h)
            set(Calendar.MINUTE, m)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        var trigger = calendar.timeInMillis
        if (trigger <= now + 2_000L) {
            calendar.add(Calendar.DAY_OF_MONTH, 1)
            trigger = calendar.timeInMillis
        }
        val pi = pendingIntent(context)
        val manager = alarmManager(context)
        manager.cancel(pi)
        if (canScheduleExact(context)) {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pi)
        } else {
            // setAlarmClock 属于系统时钟闹钟，无需精确闹钟权限且可穿透 Doze。
            val showIntent = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0,
            )
            manager.setAlarmClock(AlarmManager.AlarmClockInfo(trigger, showIntent), pi)
        }
        prefs(context).edit().putLong(KEY_NEXT_TRIGGER, trigger).apply()
        return trigger
    }

    fun cancel(context: Context) {
        alarmManager(context).cancel(pendingIntent(context))
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, false)
            .remove(KEY_NEXT_TRIGGER)
            .apply()
    }

    fun rescheduleIfEnabled(context: Context): Long? {
        val p = prefs(context)
        if (!p.getBoolean(KEY_ENABLED, false)) return null
        return schedule(context, p.getInt(KEY_HOUR, 21), p.getInt(KEY_MINUTE, 0))
    }

    fun status(context: Context): Map<String, Any?> {
        val p = prefs(context)
        return mapOf(
            "enabled" to p.getBoolean(KEY_ENABLED, false),
            "hour" to p.getInt(KEY_HOUR, 21),
            "minute" to p.getInt(KEY_MINUTE, 0),
            "nextTrigger" to p.getLong(KEY_NEXT_TRIGGER, 0L),
            "exactAllowed" to canScheduleExact(context),
            "notificationsEnabled" to notificationsEnabled(context),
            "channelImportance" to (
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    notificationManager(context).getNotificationChannel(CHANNEL_ID)?.importance
                        ?: -1
                else -1
                ),
        )
    }

    fun showNotification(context: Context, isTest: Boolean) {
        ensureChannel(context)
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val contentIntent = PendingIntent.getActivity(context, 0, launchIntent, flags)

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            Notification.Builder(context)
        }
        val title = if (isTest) "心光 · 提醒测试" else "心光 · 今日心情"
        val body = if (isTest) {
            "这是一条温柔的测试提醒，每天此时见。"
        } else {
            "花三分钟，写下此刻的自己吧。"
        }
        builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            builder.setChannelId(CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            builder.setPriority(Notification.PRIORITY_HIGH)
        }
        notificationManager(context).notify(
            if (isTest) NOTIFICATION_ID + 1 else NOTIFICATION_ID,
            builder.build(),
        )
    }
}
