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
 * 原生每日提醒调度器（V3.1.1 覆盖安装加固 + 温暖心语内容）。
 *
 * V3.1 的遗留风险：
 * - ensureChannel 在渠道被关闭时会 delete + create，覆盖旧版安装时系统渠道
 *   尚带残留状态，部分国产 ROM 会在 createNotificationChannel 抛异常；
 *   而 MainActivity.configureFlutterEngine 同步调用它，异常直接变成启动闪退。
 * - setExactAndAllowWhileIdle 在权限竞态下可能抛 SecurityException。
 *
 * V3.1.1：
 * - 渠道绝不删除重建；已存在即保持用户设置，不存在才安全创建并 try-catch；
 * - 闹钟调度三级降级并全程保护，任何原生异常都不会冒泡到 Flutter 启动路径；
 * - 提醒正文改为本地 3829 条心语库的每日一句，不再催促「写日记」。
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

    /**
     * 仅在渠道不存在时创建；绝不 deleteNotificationChannel，
     * 避免覆盖安装时渠道状态重置或 ROM 抛异常导致启动崩溃。
     */
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            val manager = notificationManager(context)
            if (manager.getNotificationChannel(CHANNEL_ID) != null) return
            val channel = NotificationChannel(
                CHANNEL_ID,
                "两三句 · 每日心语",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "每天此时送上一句温柔的话"
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 120, 200, 120)
                setSound(null, null)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        } catch (_: Exception) {
            // 渠道创建失败不阻断应用启动，由通知发布时再降级处理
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

    /** 保存设置并排定下一次提醒，返回下次触发的毫秒时间戳；失败返回 0。 */
    fun schedule(context: Context, hour: Int, minute: Int): Long {
        val h = hour.coerceIn(0, 23)
        val m = minute.coerceIn(0, 59)
        ensureChannel(context)
        try {
            prefs(context).edit()
                .putBoolean(KEY_ENABLED, true)
                .putInt(KEY_HOUR, h)
                .putInt(KEY_MINUTE, m)
                .apply()
        } catch (_: Exception) {
            return 0L
        }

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
        return try {
            val pi = pendingIntent(context)
            val manager = alarmManager(context)
            manager.cancel(pi)
            var scheduled = false
            if (canScheduleExact(context)) {
                try {
                    manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pi)
                    scheduled = true
                } catch (_: Exception) {
                    // 精确闹钟权限竞态，继续走时钟闹钟 / 模糊闹钟降级
                }
            }
            if (!scheduled) {
                try {
                    val showIntent = PendingIntent.getActivity(
                        context,
                        0,
                        Intent(context, MainActivity::class.java),
                        PendingIntent.FLAG_UPDATE_CURRENT or
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                PendingIntent.FLAG_IMMUTABLE
                            } else 0,
                    )
                    manager.setAlarmClock(AlarmManager.AlarmClockInfo(trigger, showIntent), pi)
                    scheduled = true
                } catch (_: Exception) {
                }
            }
            if (!scheduled) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pi)
            }
            prefs(context).edit().putLong(KEY_NEXT_TRIGGER, trigger).apply()
            trigger
        } catch (_: Exception) {
            0L
        }
    }

    fun cancel(context: Context) {
        try {
            alarmManager(context).cancel(pendingIntent(context))
            prefs(context).edit()
                .putBoolean(KEY_ENABLED, false)
                .remove(KEY_NEXT_TRIGGER)
                .apply()
        } catch (_: Exception) {
        }
    }

    fun rescheduleIfEnabled(context: Context): Long? {
        return try {
            val p = prefs(context)
            if (!p.getBoolean(KEY_ENABLED, false)) return null
            schedule(context, p.getInt(KEY_HOUR, 21), p.getInt(KEY_MINUTE, 0))
        } catch (_: Exception) {
            null
        }
    }

    fun status(context: Context): Map<String, Any?> {
        return try {
            val p = prefs(context)
            mapOf(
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
        } catch (_: Exception) {
            mapOf("enabled" to false)
        }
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
            // 部分国产 ROM 不支持 ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS，
            // 会静默忽略而不是抛异常；先 resolveActivity 再决定是否使用，避免按钮「点了没反应」。
            val direct = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                .setData(Uri.parse("package:${context.packageName}"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (direct.resolveActivity(context.packageManager) != null) {
                try {
                    context.startActivity(direct)
                    return true
                } catch (_: Exception) {
                }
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

    /** V3.4：取桌面组件当日独立随机句（含用户自有心语，与主屏当日句不同）。 */
    private fun warmQuote(context: Context): String = try {
        val quote = XinguangWidgetProvider.dailyQuote(context)
        if (quote.isBlank()) "今天也请温柔地对待自己。" else quote
    } catch (_: Exception) {
        "今天也请温柔地对待自己。"
    }

    fun showNotification(context: Context, isTest: Boolean) {
        ensureChannel(context)
        try {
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
            val quote = warmQuote(context)
            val title = if (isTest) "两三句 · 提醒测试" else "两三句 · 此刻想对你说"
            builder
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(title)
                .setContentText(quote)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setContentIntent(contentIntent)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                builder.setStyle(Notification.BigTextStyle().bigText(quote))
                builder.setChannelId(CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                builder.setPriority(Notification.PRIORITY_HIGH)
            }
            notificationManager(context).notify(
                if (isTest) NOTIFICATION_ID + 1 else NOTIFICATION_ID,
                builder.build(),
            )
        } catch (_: Exception) {
            // 权限被系统临时撤销时不让 BroadcastReceiver / MethodChannel 崩溃
        }
    }
}
