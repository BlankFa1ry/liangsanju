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
 * 心光 · 4×1 单层玻璃心语小组件（V3.1）。
 * 每天从本地 3829 条心语库确定性选句，支持两种样式：
 * - glass：单张圆角壁纸折射模糊位图，无任何叠加框；
 * - clean：完全透明融合系统桌面（推荐荣耀 MagicOS），文字亮度自适应。
 */
class XinguangWidgetProvider : AppWidgetProvider() {

    companion object {
        const val PREF_NAME = "XinguangWidgetPrefs"
        const val KEY_QUOTE = "quote"
        const val KEY_MANUAL_DATE = "manual_date"
        const val KEY_STYLE = "style"
        const val STYLE_GLASS = "glass"
        const val STYLE_CLEAN = "clean"

        fun dailyQuote(context: Context): String = try {
            val json = context.assets.open("affirmations.json")
                .bufferedReader(Charsets.UTF_8).use { it.readText() }
            val array = JSONArray(json)
            if (array.length() == 0) {
                "今天也请温柔地对待自己。"
            } else {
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

        fun currentStyle(context: Context): String =
            context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
                .getString(KEY_STYLE, STYLE_GLASS) ?: STYLE_GLASS

        fun setStyle(context: Context, style: String) {
            val safe = if (style == STYLE_CLEAN) STYLE_CLEAN else STYLE_GLASS
            context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
                .edit().putString(KEY_STYLE, safe).apply()
            refreshAll(context)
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
            val style = currentStyle(context)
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
                rendered = GlassWidgetRenderer.render(context, wPx, hPx, style)
            } catch (_: Exception) {
                // 壁纸读取受限时保持完全透明，仅靠文字阴影保证可读性
            }

            if (rendered?.bitmap != null) {
                views.setImageViewBitmap(R.id.widget_glass_bg, rendered.bitmap)
            } else {
                views.setImageViewResource(
                    R.id.widget_glass_bg,
                    android.R.color.transparent,
                )
            }

            val darkText = rendered?.darkText == true
            views.setTextColor(
                R.id.widget_quote,
                if (darkText) 0xFF232830.toInt() else 0xFFFFFFFF.toInt(),
            )
            views.setInt(
                R.id.widget_quote,
                "setShadowColor",
                if (darkText) 0x66FFFFFF.toInt() else 0x99000000.toInt(),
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
        refreshAll(context)
    }
}
