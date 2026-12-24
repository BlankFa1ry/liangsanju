package com.xinguang.xinguang_app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.math.abs

/**
 * 心光 · 4×1 桌面真折射玻璃心语小组件。
 * 每天从本地 3829 条心语库确定性选句，壁纸折射模糊实时渲染，无需联网；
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
                // 4×1 横条优先挑适合单行/双行展示的短句，保证文字填满而不被截断。
                val all = (0 until array.length()).map { array.getString(it) }
                val short = all.filter { it.length <= 28 }
                val pool = if (short.size >= 100) short else all
                val days = ChronoUnit.DAYS.between(
                    LocalDate.of(2020, 1, 1), LocalDate.now()
                )
                pool[abs(days).toInt() % pool.size]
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

            // 读取当前壁纸做真折射模糊，失败时保留布局中的渐变兜底底图。
            try {
                val options = manager.getAppWidgetOptions(appWidgetId)
                val density = context.resources.displayMetrics.density
                val wPx = ((options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250) +
                    options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 250)) / 2f *
                    density).toInt().coerceIn(160, 1400)
                val hPx = ((options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 40) +
                    options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 40)) / 2f *
                    density).toInt().coerceIn(80, 800)
                GlassWidgetRenderer.render(context, wPx, hPx)?.let { bmp ->
                    views.setImageViewBitmap(R.id.widget_glass_bg, bmp)
                }
            } catch (_: Exception) {
                // 壁纸读取被系统限制时继续使用静态玻璃底图
            }

            views.setTextViewText(
                R.id.widget_date,
                "${now.monthValue}·${now.dayOfMonth}"
            )
            views.setTextViewText(R.id.widget_quote, quote)
            manager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == Intent.ACTION_WALLPAPER_CHANGED) {
            refreshAll(context)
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
