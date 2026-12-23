package com.xinguang.xinguang_app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews
import org.json.JSONArray
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.math.abs

/**
 * 心光 · 桌面透明心语小组件。
 * 每天按日期从本地 3829 条心语库确定性选句，无需联网；
 * APP 前台打开或用户手动换句时会同步覆盖当日显示。
 */
class XinguangWidgetProvider : AppWidgetProvider() {

    companion object {
        const val PREF_NAME = "XinguangWidgetPrefs"
        const val KEY_QUOTE = "quote"
        const val KEY_MANUAL_DATE = "manual_date"

        fun dailyQuote(context: Context): String = try {
            val json = context.assets.open("affirmations.json")
                .bufferedReader(Charsets.UTF_8).use { it.readText() }
            val array = JSONArray(json)
            if (array.length() == 0) {
                "今天也请温柔地对待自己。"
            } else {
                val days = ChronoUnit.DAYS.between(
                    LocalDate.of(2020, 1, 1), LocalDate.now()
                )
                array.getString(abs(days).toInt() % array.length())
            }
        } catch (_: Exception) {
            "今天也请温柔地对待自己。"
        }

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, XinguangWidgetProvider::class.java)
            )
            for (id in ids) updateView(context, manager, id)
        }

        internal fun updateView(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val today = LocalDate.now().toString()
            val prefs = context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
            val quote = if (prefs.getString(KEY_MANUAL_DATE, "") == today) {
                prefs.getString(KEY_QUOTE, "")?.takeIf { it.isNotEmpty() }
                    ?: dailyQuote(context)
            } else {
                dailyQuote(context)
            }
            val now = LocalDate.now()
            val views = RemoteViews(context.packageName, R.layout.widget_transparent_quote)
            views.setTextViewText(
                R.id.widget_date,
                "${now.monthValue}月${now.dayOfMonth}日 · 今日心语"
            )
            views.setTextViewText(R.id.widget_quote, quote)
            manager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) updateView(context, appWidgetManager, id)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        refreshAll(context)
    }
}
