package com.xinguang.xinguang_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.TypedValue
import android.widget.RemoteViews
import org.json.JSONArray
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.util.Random

/**
 * 两三句 · 4×1 单层玻璃心语小组件（V3.4）。
 *
 * 稳定性沿革：
 * - V3.1.1：移除 RemoteViews 不存在的 setShadowColor，避免桌面进程 ActionException 灰屏；
 * - V3.3：固定单层折射材质，不再暴露无效样式开关；
 * - V3.4：桌面组件与 APP 主屏「解耦」：
 *   1) APP 只同步「主屏今日心语」与「用户自有心语池」，不再把主页句子写进组件；
 *   2) 组件按「当天日期 + 组件 ID」伪随机独立选句，一天一变，且强制排除主页今日句与昨天组件句；
 *   3) 新增独立每日闹钟（00:05，setAndAllowWhileIdle）与开机/时间变更/亮屏补偿，
 *      避免系统 24h 轮询被省电策略拖延导致「好几天不变」；
 *   4) 用户设为心语的笔记会按约 1/3 概率出现在桌面，形成「给自己的惊喜」。
 */
class XinguangWidgetProvider : AppWidgetProvider() {

    companion object {
        const val PREF_NAME = "XinguangWidgetPrefs"
        /** 主屏当前今日心语，仅用于「桌面不得与主页重复」的排除集合。 */
        const val KEY_APP_QUOTE = "app_quote"
        /** 用户从笔记设为心语的句子（JSON 数组字符串）。 */
        const val KEY_PERSONAL_QUOTES = "personal_quotes"
        const val KEY_WIDGET_DATE = "widget_date"
        const val KEY_WIDGET_QUOTE = "widget_quote"
        const val KEY_LAST_DATE = "widget_last_date"
        const val KEY_LAST_QUOTE = "widget_last_quote"

        // 兼容旧键：仅保留常量，V3.4 起不再用它们覆盖组件独立选句。
        const val KEY_QUOTE = "quote"
        const val KEY_MANUAL_DATE = "manual_date"

        const val ACTION_DAILY_REFRESH = "com.xinguang.xinguang_app.WIDGET_DAILY_REFRESH"
        private const val ALARM_REQUEST_CODE = 20261225
        private const val PERSONAL_SURPRISE_MOD = 3

        private fun prefs(context: Context) =
            context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)

        /** 内置 3829 条心语中适合 4×1 组件的短句池。 */
        private fun basePool(context: Context): List<String> = try {
            val json = context.assets.open("affirmations.json")
                .bufferedReader(Charsets.UTF_8).use { it.readText() }
            val array = JSONArray(json)
            val all = (0 until array.length()).map { array.getString(it).trim() }
                .filter { it.isNotEmpty() }
            val short = all.filter { it.length <= 28 }
            if (short.size >= 100) short else all
        } catch (_: Exception) {
            emptyList()
        }

        private fun personalPool(context: Context): List<String> = try {
            val raw = prefs(context).getString(KEY_PERSONAL_QUOTES, "").orEmpty()
            if (raw.isBlank()) emptyList()
            else {
                val arr = JSONArray(raw)
                (0 until arr.length()).map { arr.getString(it).trim() }
                    .filter { it.isNotEmpty() && it.length <= 48 }
            }
        } catch (_: Exception) {
            emptyList()
        }

        /**
         * 纯选句逻辑（便于对照单测）：按日期+组件ID确定性伪随机，
         * 一天一变、不重复主页句与昨天组件句，并混入用户自有心语。
         */
        internal fun pickQuote(
            date: LocalDate,
            appWidgetId: Int,
            base: List<String>,
            personal: List<String>,
            appQuote: String,
            yesterdayQuote: String?,
        ): String {
            val excluded = buildSet {
                if (appQuote.isNotBlank()) add(appQuote)
                if (!yesterdayQuote.isNullOrBlank()) add(yesterdayQuote)
            }
            val seed = date.toEpochDay() * 2654435761L +
                appWidgetId.toLong() * 40503L + 20201225L
            val random = Random(seed)

            // 约 1/3 概率从用户自己的笔记心语里抽一句，制造「给自己一个惊喜」。
            if (personal.isNotEmpty() && random.nextInt(PERSONAL_SURPRISE_MOD) == 0) {
                val own = personal.filterNot { excluded.contains(it) }
                if (own.isNotEmpty()) return own[random.nextInt(own.size)]
            }

            val candidates = base.filterNot { excluded.contains(it) }
            val ownFallback = personal.filterNot { excluded.contains(it) }
            val pool = when {
                candidates.isNotEmpty() -> candidates
                ownFallback.isNotEmpty() -> ownFallback
                personal.isNotEmpty() -> personal
                base.isNotEmpty() -> base
                else -> listOf("今天也请温柔地对待自己。")
            }
            return pool[random.nextInt(pool.size)]
        }

        /**
         * 当日组件句：当天已抽过则沿用，跨天重新伪随机抽取并落盘。
         * 任何异常都回落到确定性短句，保证绝不出现空白组件。
         */
        fun dailyQuote(context: Context, appWidgetId: Int = 0): String {
            val today = try { LocalDate.now().toString() } catch (_: Exception) { "" }
            val p = try { prefs(context) } catch (_: Exception) { null }
            if (today.isNotEmpty() && p != null &&
                p.getString(KEY_WIDGET_DATE, "") == today
            ) {
                val cached = p.getString(KEY_WIDGET_QUOTE, "").orEmpty()
                if (cached.isNotEmpty()) return cached
            }
            val base = basePool(context)
            val personal = personalPool(context)
            val appQuote = p?.getString(KEY_APP_QUOTE, "").orEmpty()
            val yesterday = try { LocalDate.now().minusDays(1) } catch (_: Exception) { null }
            val lastQuote = if (yesterday != null && p?.getString(KEY_LAST_DATE, "") == yesterday.toString()) {
                p.getString(KEY_LAST_QUOTE, "")
            } else null
            val quote = try {
                pickQuote(
                    LocalDate.now(), appWidgetId, base, personal, appQuote, lastQuote,
                )
            } catch (_: Exception) {
                base.firstOrNull() ?: "今天也请温柔地对待自己。"
            }
            try {
                p?.edit()
                    ?.putString(KEY_WIDGET_DATE, today)
                    ?.putString(KEY_WIDGET_QUOTE, quote)
                    ?.putString(KEY_LAST_DATE, today)
                    ?.putString(KEY_LAST_QUOTE, quote)
                    ?.apply()
            } catch (_: Exception) {
                // 偏好不可写时本次仍能正常展示，次日重新抽取
            }
            return quote
        }

        /** 每日 00:05 自续订闹钟；setAndAllowWhileIdle 不需精确闹钟权限，且可在 Doze 下唤醒。 */
        fun scheduleDailyRefresh(context: Context) {
            try {
                val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
                val intent = Intent(context, XinguangWidgetProvider::class.java)
                    .setAction(ACTION_DAILY_REFRESH)
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
                val pi = PendingIntent.getBroadcast(context, ALARM_REQUEST_CODE, intent, flags)
                val next = LocalDateTime.now().toLocalDate().plusDays(1)
                    .atTime(0, 5)
                    .atZone(ZoneId.systemDefault())
                    .toInstant()
                    .toEpochMilli()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pi)
                } else {
                    @Suppress("DEPRECATION")
                    alarm.set(AlarmManager.RTC_WAKEUP, next, pi)
                }
            } catch (_: Exception) {
                // 闹钟排定失败时仍有系统 updatePeriodMillis 与亮屏补偿兜底
            }
        }

        fun cancelDailyRefresh(context: Context) {
            try {
                val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
                val intent = Intent(context, XinguangWidgetProvider::class.java)
                    .setAction(ACTION_DAILY_REFRESH)
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
                alarm.cancel(PendingIntent.getBroadcast(context, ALARM_REQUEST_CODE, intent, flags))
            } catch (_: Exception) {
            }
        }

        fun refreshAll(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, XinguangWidgetProvider::class.java),
                )
                for (id in ids) updateView(context, manager, id)
            } catch (_: Exception) {
                // 覆盖安装或桌面未就绪时不应影响主进程
            }
        }

        /** 按文案长度选字号，让一句话尽量填满 4×1 组件而不被截断。 */
        private fun textSizeSp(quote: String): Float = when {
            quote.length <= 14 -> 17f
            quote.length <= 22 -> 15f
            quote.length <= 32 -> 13f
            else -> 11f
        }

        internal fun updateView(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val quote = dailyQuote(context, appWidgetId)
            try {
                val views = RemoteViews(context.packageName, R.layout.widget_transparent_quote)
                var rendered: GlassResult? = null
                try {
                    val options = manager.getAppWidgetOptions(appWidgetId)
                    val density = context.resources.displayMetrics.density
                    val wPx = ((options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250) +
                        options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 250)) / 2f *
                        density).toInt().coerceIn(160, 1400)
                    val hPx = ((options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 40) +
                        options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 40)) / 2f *
                        density).toInt().coerceIn(80, 800)
                    rendered = GlassWidgetRenderer.render(context, wPx, hPx)
                } catch (_: Exception) {
                    // 壁纸读取受限时保持完全透明，仅靠文字颜色保证可读性
                }

                val bitmap = rendered?.bitmap
                if (bitmap != null) {
                    views.setImageViewBitmap(R.id.widget_glass_bg, bitmap)
                } else {
                    views.setImageViewResource(
                        R.id.widget_glass_bg,
                        R.drawable.widget_bg_transparent,
                    )
                }

                val darkText = rendered?.darkText == true
                views.setTextColor(
                    R.id.widget_quote,
                    if (darkText) 0xFF232830.toInt() else 0xFFFFFFFF.toInt(),
                )
                views.setTextViewTextSize(
                    R.id.widget_quote,
                    TypedValue.COMPLEX_UNIT_SP,
                    textSizeSp(quote),
                )
                views.setTextViewText(R.id.widget_quote, quote)
                manager.updateAppWidget(appWidgetId, views)
            } catch (_: Exception) {
                // 极端情况下用最简纯文字布局兜底，绝不出现「无法加载小组件」
                try {
                    val fallback = RemoteViews(
                        context.packageName,
                        android.R.layout.simple_list_item_1,
                    )
                    fallback.setTextViewText(android.R.id.text1, quote)
                    fallback.setTextColor(android.R.id.text1, 0xFFFFFFFF.toInt())
                    manager.updateAppWidget(appWidgetId, fallback)
                } catch (_: Exception) {
                }
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_DAILY_REFRESH -> {
                scheduleDailyRefresh(context)
                refreshAll(context)
            }
            Intent.ACTION_USER_PRESENT -> {
                // 省电策略延迟闹钟时，亮屏兜底检查是否跨天
                val today = try { LocalDate.now().toString() } catch (_: Exception) { "" }
                if (today.isNotEmpty() && prefs(context).getString(KEY_WIDGET_DATE, "") != today) {
                    scheduleDailyRefresh(context)
                    refreshAll(context)
                }
            }
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> {
                scheduleDailyRefresh(context)
                refreshAll(context)
            }
            Intent.ACTION_WALLPAPER_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED -> refreshAll(context)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        scheduleDailyRefresh(context)
        for (id in appWidgetIds) updateView(context, appWidgetManager, id)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle?,
    ) {
        updateView(context, appWidgetManager, appWidgetId)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        scheduleDailyRefresh(context)
        refreshAll(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelDailyRefresh(context)
    }
}
