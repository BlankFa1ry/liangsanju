package com.xinguang.xinguang_app

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.time.LocalDate
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    private val filesChannel = "com.xinguang.xinguang_app/files"
    private val widgetChannel = "com.xinguang.xinguang_app/widget"
    private val reminderChannel = "com.xinguang.xinguang_app/reminder"

    companion object {
        // 原生启动副作用在后台单线程执行，任何异常都不得阻断 Flutter 引擎启动。
        private val startupExecutor = Executors.newSingleThreadExecutor { r ->
            Thread(r, "xinguang-startup").apply { isDaemon = true }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        startupExecutor.execute {
            runCatching { DailyReminder.ensureChannel(this) }
            runCatching { DailyReminder.rescheduleIfEnabled(this) }
            runCatching { XinguangWidgetProvider.scheduleDailyRefresh(this) }
            runCatching { XinguangWidgetProvider.refreshAll(this) }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, reminderChannel)
            .setMethodCallHandler { call, result ->
                runCatching {
                    when (call.method) {
                        "schedule" -> {
                            val hour = call.argument<Int>("hour") ?: 21
                            val minute = call.argument<Int>("minute") ?: 0
                            result.success(DailyReminder.schedule(this, hour, minute))
                        }
                        "cancel" -> {
                            DailyReminder.cancel(this)
                            result.success(null)
                        }
                        "sendTest" -> {
                            DailyReminder.showNotification(this, true)
                            result.success(null)
                        }
                        "status" -> result.success(DailyReminder.status(this))
                        "openSettings" -> {
                            try {
                                val intent = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                                startActivity(intent)
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("SETTINGS_FAILED", e.message, null)
                            }
                        }
                        "openExactAlarmSettings" ->
                            result.success(DailyReminder.openExactAlarmSettings(this))
                        "openBatteryOptimizationSettings" ->
                            result.success(DailyReminder.openBatteryOptimizationSettings(this))
                        else -> result.notImplemented()
                    }
                }.onFailure { e ->
                    result.error("NATIVE_ERROR", e.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, filesChannel)
            .setMethodCallHandler { call, result ->
                runCatching {
                    when (call.method) {
                        "saveToDownload" -> {
                            val fileName = call.argument<String>("fileName")
                                ?: "xinguang_backup.json"
                            val content = call.argument<String>("content").orEmpty()
                            result.success(saveToDownload(fileName, content))
                        }
                        else -> result.notImplemented()
                    }
                }.onFailure { e ->
                    result.error("SAVE_FAILED", e.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannel)
            .setMethodCallHandler { call, result ->
                runCatching {
                    when (call.method) {
                        "updateQuote" -> {
                            // V3.4：APP 只同步「主屏今日句」与「用户自有心语池」，
                            // 绝不直接覆盖桌面组件句，保证桌面每天独立随机且与主页不同。
                            val appQuote = call.argument<String>("app_quote")
                                ?: call.argument<String>("quote").orEmpty()
                            val personalQuotes = call.argument<List<String>>("personal_quotes")
                            val json = org.json.JSONArray().apply {
                                personalQuotes?.forEach { put(it) }
                            }
                            val prefs = getSharedPreferences(
                                XinguangWidgetProvider.PREF_NAME,
                                Context.MODE_PRIVATE,
                            )
                            prefs.edit()
                                .putString(XinguangWidgetProvider.KEY_APP_QUOTE, appQuote)
                                .putString(XinguangWidgetProvider.KEY_PERSONAL_QUOTES, json.toString())
                                .apply()
                            XinguangWidgetProvider.refreshAll(this)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                }.onFailure { e ->
                    result.error("WIDGET_ERROR", e.message, null)
                }
            }
    }

    /** 直接写入公共「下载」目录，文件管理器可见；失败时回退应用私有目录。 */
    private fun saveToDownload(fileName: String, content: String): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(
                    MediaStore.Downloads.MIME_TYPE,
                    if (fileName.endsWith(".xg"))
                        "application/octet-stream"
                    else "application/json",
                )
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(
                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                values,
            ) ?: return fallbackSave(fileName, content)
            contentResolver.openOutputStream(uri)?.use {
                it.write(content.toByteArray(Charsets.UTF_8))
            }
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            return "下载/$fileName"
        }
        @Suppress("DEPRECATION")
        val dir = Environment.getExternalStoragePublicDirectory(
            Environment.DIRECTORY_DOWNLOADS,
        )
        val file = File(dir, fileName)
        file.writeText(content, Charsets.UTF_8)
        return file.absolutePath
    }

    private fun fallbackSave(fileName: String, content: String): String {
        val file = File(getExternalFilesDir(null), fileName)
        file.writeText(content, Charsets.UTF_8)
        return file.absolutePath
    }
}
