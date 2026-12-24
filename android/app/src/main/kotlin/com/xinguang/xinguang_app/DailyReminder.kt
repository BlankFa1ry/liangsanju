package com.xinguang.xinguang_app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import java.util.Calendar

/**
 * 原生可靠每日提醒调度器（V3.1 修复版）。
 *
 * V3 的缺陷：
 * - ensureChannel 每次调度都删除并重建渠道，MagicOS 上会造成渠道状态反复重置；
 * - notificationsEnabled 读无效的 Settings.Secure "notification_enabled"，误判权限；
 * - 缺少精确闹钟与电池优化诊断入口。
 *
 * V3.1：渠道仅在不存在或被禁用时创建；权限用 NotificationManagerCompat 标准判断；
 * 提供精确闹钟 / 电池优化引导，所有原生状态统一由 status() 暴露给 Flutter。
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

    /** 仅在渠道不存在或用户手动关闭（IMPORTANCE_NONE）时创建，绝不每次调度都删除重建。 */
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = notificationManager(context)
        val existing = try {
            manager.getNotificationChannel(CHANNEL_ID)
        } catch (_: Exception) {
            null
        }
        if (existing != null && existing.importance != NotificationManager.IMPORTANCE_NONE) {
            return
        }
        if (existing != null) {
            try {
                manager.deleteNotificationChannel(CHANNEL_ID)
            } catch (_: Exception) {
            }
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

    fun isBatteryOptimizationIgnored(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                pm.isIgnoringBatteryOptimizations(context.packageName)
            } catch (_: Exception) {
                true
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
            val channel = try {
                notificationManager(context).getNotificationChannel(CHANNEL_ID)
            } catch (_: Exception) {
                null
            }
            if (channel != null && channel.importance == NotificationManager.IMPORTANCE_NONE) {
                return false
            }
        }
        return try {
            NotificationManagerCompat.from(context).areNotificationsEnabled()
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
            "batteryOptimizationIgnored" to isBatteryOptimizationIgnored(context),
            "channelImportance" to (
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    try {
                        notificationManager(context).getNotificationChannel(CHANNEL_ID)?.importance
                            ?: -1
                    } catch (_: Exception) {
                        -1
                    }
                else -1
                ),
        )
    }

    fun openExactAlarmSettings(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                context.startActivity(
                    Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }

    fun openBatteryOptimizationSettings(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                context.startActivity(
                    Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                        .setData(Uri.parse("package:${context.packageName}"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                return true
            } catch (_: Exception) {
            }
            try {
                context.startActivity(
                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                return true
            } catch (_: Exception) {
            }
        }
        return false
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
        try {
            notificationManager(context).notify(
                if (isTest) NOTIFICATION_ID + 1 else NOTIFICATION_ID,
                builder.build(),
            )
        } catch (_: Exception) {
            // 权限被系统临时撤销时不让 BroadcastReceiver 崩溃
        }
    }
}
