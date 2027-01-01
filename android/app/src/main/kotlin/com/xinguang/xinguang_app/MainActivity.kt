package com.xinguang.xinguang_app

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.OnlineModelConfig
import com.k2fsa.sherpa.onnx.OnlineRecognizer
import com.k2fsa.sherpa.onnx.OnlineRecognizerConfig
import com.k2fsa.sherpa.onnx.OnlineZipformer2CtcModelConfig
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.time.LocalDate
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    private val filesChannel = "com.xinguang.xinguang_app/files"
    private val widgetChannel = "com.xinguang.xinguang_app/widget"
    private val reminderChannel = "com.xinguang.xinguang_app/reminder"
    private val audioChannel = "com.xinguang.xinguang_app/audio"

    // V1.0.1 语音便签：AudioRecord 直接录 16kHz 单声道 PCM 并写成 WAV，
    // 回放走 MediaPlayer，转文字直接喂给本地 sherpa-onnx 模型，全程离线。
    private var audioRecord: AudioRecord? = null
    private var recordThread: Thread? = null
    private var recordPath: String? = null
    private var recordStart = 0L
    @Volatile
    private var recordRunning = false
    private var player: MediaPlayer? = null
    private var pendingPermResult: MethodChannel.Result? = null

    // V1.0.1 离线语音转文字（中文流式 int8 小模型，约 25MB，仅本机）。
    private val asrExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xinguang-asr").apply { isDaemon = true }
    }
    @Volatile
    private var asrRecognizer: OnlineRecognizer? = null
    private val asrSampleRate = 16000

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


        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioChannel)
            .setMethodCallHandler { call, result ->
                runCatching {
                    when (call.method) {
                        "requestPermission" -> {
                            if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
                                PackageManager.PERMISSION_GRANTED
                            ) {
                                result.success(true)
                            } else {
                                pendingPermResult = result
                                requestPermissions(
                                    arrayOf(Manifest.permission.RECORD_AUDIO),
                                    1001,
                                )
                            }
                        }
                        "startRecording" -> {
                            val path = call.argument<String>("path")
                            if (path == null) {
                                result.error("NO_PATH", "missing output path", null)
                            } else {
                                startVoiceRecording(path)
                                result.success(true)
                            }
                        }
                        "stopRecording" -> result.success(stopVoiceRecording())
                        "cancelRecording" -> {
                            cancelVoiceRecording()
                            result.success(null)
                        }
                        "play" -> {
                            val path = call.argument<String>("path").orEmpty()
                            result.success(playVoice(path))
                        }
                        "stopPlay" -> {
                            stopVoicePlay()
                            result.success(null)
                        }
                        "delete" -> {
                            val path = call.argument<String>("path").orEmpty()
                            if (path.isNotEmpty()) runCatching { File(path).delete() }
                            result.success(null)
                        }
                        "transcribe" -> {
                            val path = call.argument<String>("path").orEmpty()
                            transcribeVoice(path, result)
                        }

                        else -> result.notImplemented()
                    }
                }.onFailure { e ->
                    result.error("AUDIO_ERROR", e.message, null)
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

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 1001) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }

    private fun startVoiceRecording(path: String) {
        cancelVoiceRecording()
        val minBuf = AudioRecord.getMinBufferSize(
            asrSampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        val bufSize = maxOf(minBuf, 6400)
        val ar = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            asrSampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            bufSize,
        )
        if (ar.state != AudioRecord.STATE_INITIALIZED) {
            runCatching { ar.release() }
            throw IllegalStateException("AudioRecord init failed")
        }
        val file = File(path)
        file.parentFile?.mkdirs()
        val raf = RandomAccessFile(file, "rw")
        raf.setLength(0)
        // 先占位 44 字节 WAV 头，录完再回填真实长度。
        raf.write(ByteArray(44))
        ar.startRecording()
        audioRecord = ar
        recordPath = path
        recordStart = System.currentTimeMillis()
        recordRunning = true
        recordThread = Thread({ recordLoop(ar, raf) }, "xinguang-record").apply {
            isDaemon = true
            start()
        }
    }

    private fun recordLoop(ar: AudioRecord, raf: RandomAccessFile) {
        val buf = ByteArray(3200)
        var total = 0L
        try {
            while (recordRunning) {
                val n = ar.read(buf, 0, buf.size)
                if (n > 0) {
                    raf.write(buf, 0, n)
                    total += n
                } else if (n < 0) {
                    break
                }
            }
        } catch (_: Exception) {
            // 录音被主动停止或设备打断，都按已录部分收尾。
        }
        try {
            raf.seek(0)
            raf.write(
                wavHeader(
                    dataBytes = total,
                    sampleRate = asrSampleRate,
                    channels = 1,
                    bitsPerSample = 16,
                ),
            )
            raf.close()
        } catch (_: Exception) {
        }
    }

    private fun wavHeader(
        dataBytes: Long,
        sampleRate: Int,
        channels: Int,
        bitsPerSample: Int,
    ): ByteArray {
        val byteRate = sampleRate * channels * bitsPerSample / 8
        val blockAlign = channels * bitsPerSample / 8
        val bb = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        bb.put("RIFF".toByteArray(Charsets.US_ASCII))
        bb.putInt((36 + dataBytes).toInt())
        bb.put("WAVE".toByteArray(Charsets.US_ASCII))
        bb.put("fmt ".toByteArray(Charsets.US_ASCII))
        bb.putInt(16)
        bb.putShort(1)
        bb.putShort(channels.toShort())
        bb.putInt(sampleRate)
        bb.putInt(byteRate)
        bb.putShort(blockAlign.toShort())
        bb.putShort(bitsPerSample.toShort())
        bb.put("data".toByteArray(Charsets.US_ASCII))
        bb.putInt(dataBytes.toInt())
        return bb.array()
    }

    private fun stopVoiceRecording(): Long {
        val ar = audioRecord ?: return 0L
        val path = recordPath
        val elapsed = System.currentTimeMillis() - recordStart
        recordRunning = false
        audioRecord = null
        recordPath = null
        runCatching { ar.stop() }
        runCatching { recordThread?.join(1500) }
        runCatching { ar.release() }
        recordThread = null
        val f = if (path != null) File(path) else null
        if (f == null || !f.exists() || f.length() <= 44) {
            f?.let { runCatching { it.delete() } }
            return 0L
        }
        return elapsed
    }

    private fun cancelVoiceRecording() {
        val ar = audioRecord
        recordRunning = false
        audioRecord = null
        if (ar != null) {
            runCatching { ar.stop() }
            runCatching { recordThread?.join(1500) }
            runCatching { ar.release() }
        }
        recordThread = null
        recordPath?.let { p ->
            runCatching {
                val f = File(p)
                if (f.exists()) f.delete()
            }
        }
        recordPath = null
    }

    // ------------------------- 离线语音转文字 -------------------------

    private fun transcribeVoice(path: String, result: MethodChannel.Result) {
        val f = File(path)
        if (path.isEmpty() || !f.exists()) {
            result.success(null)
            return
        }
        asrExecutor.execute {
            val text = runCatching { doTranscribe(f) }
                .onFailure { android.util.Log.e("XgAsr", "transcribe failed: $path", it) }
                .getOrNull()
            runOnUiThread { result.success(text) }
        }
    }

    private fun ensureAsrFile(assetName: String, target: File): File {
        val assetPath = "flutter_assets/assets/models/asr/$assetName"
        // 优先用 openFd 拿准确长度；资产被压缩时 openFd 会抛异常，退回 available() 估算。
        val expected = runCatching {
            assets.openFd(assetPath).use { it.length }
        }.getOrNull() ?: runCatching {
            assets.open(assetPath).use { it.available().toLong() }
        }.getOrNull()
        if (target.exists() && expected != null && expected > 0 && target.length() == expected) {
            return target
        }
        target.parentFile?.mkdirs()
        val tmp = File(target.parentFile, target.name + ".tmp")
        assets.open(assetPath).use { input ->
            tmp.outputStream().use { output -> input.copyTo(output, 64 * 1024) }
        }
        if (expected != null && expected > 0 && tmp.length() != expected) {
            tmp.delete()
            throw IllegalStateException("asr asset size mismatch: $assetName ${tmp.length()} != $expected")
        }
        if (tmp.length() <= 0L) {
            tmp.delete()
            throw IllegalStateException("asr asset empty: $assetName")
        }
        // 先写临时文件再替换，避免中途被杀留下半截模型导致以后每次都失败。
        if (target.exists()) target.delete()
        if (!tmp.renameTo(target)) {
            tmp.copyTo(target, overwrite = true)
            tmp.delete()
        }
        return target
    }

    private fun getRecognizer(): OnlineRecognizer {
        asrRecognizer?.let { return it }
        val dir = File(filesDir, "asr_model")
        val model = ensureAsrFile("model.int8.onnx", File(dir, "model.int8.onnx"))
        val tokens = ensureAsrFile("tokens.txt", File(dir, "tokens.txt"))
        val config = OnlineRecognizerConfig(
            featConfig = FeatureConfig(sampleRate = asrSampleRate, featureDim = 80),
            modelConfig = OnlineModelConfig(
                zipformer2Ctc = OnlineZipformer2CtcModelConfig(model = model.absolutePath),
                tokens = tokens.absolutePath,
                numThreads = 2,
                provider = "cpu",
            ),
            enableEndpoint = false,
            decodingMethod = "greedy_search",
        )
        val rec = OnlineRecognizer(config = config)
        asrRecognizer = rec
        return rec
    }

    private fun readWavSamples(file: File): FloatArray {
        val bytes = file.readBytes()
        var pos = 12
        var dataStart = 44
        var dataLen = maxOf(0, bytes.size - 44)
        while (pos + 8 <= bytes.size) {
            val id = String(bytes, pos, 4, Charsets.US_ASCII)
            val size = ByteBuffer.wrap(bytes, pos + 4, 4)
                .order(ByteOrder.LITTLE_ENDIAN).int
            if (id == "data") {
                dataStart = pos + 8
                dataLen = if (size <= 0 || size > bytes.size - dataStart) {
                    bytes.size - dataStart
                } else {
                    size
                }
                break
            }
            pos += 8 + size + (size and 1)
        }
        val n = dataLen / 2
        val out = FloatArray(n)
        for (i in 0 until n) {
            val lo = bytes[dataStart + i * 2].toInt() and 0xff
            val hi = bytes[dataStart + i * 2 + 1].toInt()
            val s = ((hi shl 8) or lo).toShort()
            out[i] = s / 32768f
        }
        return out
    }

    private fun doTranscribe(file: File): String {
        val rec = getRecognizer()
        val samples = readWavSamples(file)
        if (samples.isEmpty()) return ""
        val stream = rec.createStream()
        try {
            val chunk = 3200
            var i = 0
            while (i < samples.size) {
                val n = minOf(chunk, samples.size - i)
                stream.acceptWaveform(samples.copyOfRange(i, i + n), asrSampleRate)
                while (rec.isReady(stream)) rec.decode(stream)
                i += n
            }
            // 末尾补 0.1 秒静音，让最后一个字收尾。
            stream.acceptWaveform(FloatArray(asrSampleRate / 10), asrSampleRate)
            stream.inputFinished()
            while (rec.isReady(stream)) rec.decode(stream)
            return rec.getResult(stream).text.trim()
        } finally {
            stream.release()
        }
    }

    override fun onDestroy() {
        cancelVoiceRecording()
        stopVoicePlay()
        runCatching { asrRecognizer?.release() }
        asrRecognizer = null
        super.onDestroy()
    }

    private fun playVoice(path: String): Boolean {
        stopVoicePlay()
        if (path.isEmpty() || !File(path).exists()) return false
        val mp = MediaPlayer()
        mp.setDataSource(path)
        mp.prepare()
        mp.start()
        player = mp
        return true
    }

    private fun stopVoicePlay() {
        player?.let { mp ->
            runCatching { if (mp.isPlaying) mp.stop() }
            runCatching { mp.release() }
        }
        player = null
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
