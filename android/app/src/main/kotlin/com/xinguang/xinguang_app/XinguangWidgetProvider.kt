package com.xinguang.xinguang_app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.util.TypedValue
import android.widget.RemoteViews
import org.json.JSONArray
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.math.abs

/**
 * 心光 · 4×1 单层玻璃心语小组件（V3.1.1）。
 *
 * V3.1 加载失败根因：对 RemoteViews 调用了 setInt(..., "setShadowColor", ...)，
 * 而 RemoteViews 没有 setShadowColor 方法，桌面进程 apply 时抛 ActionException，
 * 表现为「无法加载小组件」。V3.1.1 移除该调用，改用合法的 setTextViewTextSize /
 * setTextColor，并对整个更新流程做兜底，确保任何环境下都能显示文字。
 *
 * 样式：
 * - glass：单张圆角壁纸折射模糊位图，无叠加描边框；
 * - clean：完全透明，直接透出系统桌面材质（荣耀 MagicOS 推荐）。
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
            try {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, XinguangWidgetProvider::class.java)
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
            val today = try {
                LocalDate.now().toString()
            } catch (_: Exception) {
                ""
            }
            val prefs = try {
                context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
            } catch (_: Exception) {
                null
            }
            val quote = if (today.isNotEmpty() &&
                prefs?.getString(KEY_MANUAL_DATE, "") == today
            ) {
                prefs.getString(KEY_QUOTE, "")?.takeIf { it.isNotEmpty() }
                    ?: dailyQuote(context)
            } else {
                dailyQuote(context)
            }
            val style = currentStyle(context)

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
                    rendered = GlassWidgetRenderer.render(context, wPx, hPx, style)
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
