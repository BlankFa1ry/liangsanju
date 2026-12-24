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

class MainActivity : FlutterActivity() {

    private val filesChannel = "com.xinguang.xinguang_app/files"
    private val widgetChannel = "com.xinguang.xinguang_app/widget"
    private val reminderChannel = "com.xinguang.xinguang_app/reminder"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 启动时确保通知渠道存在，并按原生偏好重排闹钟、刷新单层玻璃小组件
        DailyReminder.ensureChannel(this)
        DailyReminder.rescheduleIfEnabled(this)
        XinguangWidgetProvider.refreshAll(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, reminderChannel)
            .setMethodCallHandler { call, result ->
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
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, filesChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveToDownload" -> {
                        val fileName = call.argument<String>("fileName")
                            ?: "xinguang_backup.json"
                        val content = call.argument<String>("content").orEmpty()
                        result.success(saveToDownload(fileName, content))
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateQuote" -> {
                        val quote = call.argument<String>("quote").orEmpty()
                        val prefs = getSharedPreferences(
                            XinguangWidgetProvider.PREF_NAME,
                            Context.MODE_PRIVATE,
                        )
                        prefs.edit()
                            .putString(XinguangWidgetProvider.KEY_QUOTE, quote)
                            .putString(
                                XinguangWidgetProvider.KEY_MANUAL_DATE,
                                LocalDate.now().toString(),
                            )
                            .apply()
                        XinguangWidgetProvider.refreshAll(this)
                        result.success(null)
                    }
                    "setStyle" -> {
                        val style = call.argument<String>("style") ?: XinguangWidgetProvider.STYLE_GLASS
                        XinguangWidgetProvider.setStyle(this, style)
                        result.success(XinguangWidgetProvider.currentStyle(this))
                    }
                    "getStyle" -> result.success(XinguangWidgetProvider.currentStyle(this))
                    else -> result.notImplemented()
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
