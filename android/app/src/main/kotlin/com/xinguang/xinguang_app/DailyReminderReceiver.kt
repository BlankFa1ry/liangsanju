package com.xinguang.xinguang_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * 每日提醒接收器：
 * - 到点弹通知并自动续订次日闹钟（自续订，无需 App 常驻）；
 * - 开机、时区/时间变化、应用升级后重排闹钟，解决国产 ROM 杀进程导致提醒丢失。
 */
class DailyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            DailyReminder.ACTION_DAILY -> {
                DailyReminder.showNotification(context, false)
                DailyReminder.rescheduleIfEnabled(context)
            }
            DailyReminder.ACTION_TEST -> {
                DailyReminder.showNotification(context, true)
            }
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            "android.intent.action.TIMEZONE_CHANGED_NEW_AREA",
            Intent.ACTION_LOCALE_CHANGED,
            -> DailyReminder.rescheduleIfEnabled(context)
        }
    }
}
