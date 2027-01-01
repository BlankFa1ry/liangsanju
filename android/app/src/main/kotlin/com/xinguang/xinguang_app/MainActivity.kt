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
import com.k2fsa.sherpa.onnx.OnlineStream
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
    private var audioMethodChannel: MethodChannel? = null

    // V1.0.1 离线语音转文字（中文流式 int8 小模型，约 25MB，仅本机）。
    private val asrExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xinguang-asr").apply { isDaemon = true }
    }
    @Volatile
    private var asrRecognizer: OnlineRecognizer? = null
    private val asrSampleRate = 16000

    // V1.1 边说边出字：录音 PCM 分块实时喂给同一个流式识别器。
    // 流状态只在 asrExecutor 单线程里读写，避免录音线程与收尾线程抢同一个 stream。
    private var asrStream: OnlineStream? = null
    private var asrStreamSession = 0
    private var lastPartialText = ""
    private var sessionCounter = 0
    @Volatile
    private var recordSession = 0
    @Volatile
    private var asrFailedSession = -1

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


        val audioCh = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioChannel)
        audioMethodChannel = audioCh
        audioCh.setMethodCallHandler { call, result ->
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
                            // V1.1：录音文件由原生落在应用私有目录，Dart 侧不再依赖 path_provider。
                            val path = call.argument<String>("path")
                                ?: File(filesDir, "voice_notes/voice_${System.currentTimeMillis()}.wav").absolutePath
                            val session = startVoiceRecording(path)
                            result.success(
                                mapOf("path" to path, "session" to session),
                            )
                        }
                        "stopRecording" -> stopVoiceRecordingAsync(result)
                        "cancelRecording" -> {
                            cancelVoiceRecording()
                            result.success(null)
                        }
                        "warmUpAsr" -> {
                            asrExecutor.execute {
                                val err = runCatching { getRecognizer() }.exceptionOrNull()
                                runOnUiThread {
                                    if (err == null) {
                                        result.success(true)
                                    } else {
                                        android.util.Log.e("XgAsr", "warmUp failed", err)
                                        result.error(
                                            "ASR_INIT_FAILED",
                                            err.message ?: "本机语音模型初始化失败",
                                            null,
                                        )
                                    }
                                }
                            }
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

    private fun startVoiceRecording(path: String): Int {
        cancelVoiceRecording()
        val sess = ++sessionCounter
        recordSession = sess
        asrFailedSession = -1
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
        recordThread = Thread({ recordLoop(ar, raf, sess) }, "xinguang-record").apply {
            isDaemon = true
            start()
        }
        return sess
    }

    private fun recordLoop(ar: AudioRecord, raf: RandomAccessFile, sess: Int) {
        val buf = ByteArray(3200)
        var total = 0L
        try {
            while (recordRunning && recordSession == sess) {
                val n = ar.read(buf, 0, buf.size)
                if (n > 0) {
                    raf.write(buf, 0, n)
                    total += n
                    // 边说边出字：每 ~0.1 秒 PCM 直接送进流式识别器，不等待录音结束。
                    val usable = n - (n % 2)
                    if (usable > 0) {
                        val samples = FloatArray(usable / 2)
                        var i = 0
                        var p = 0
                        while (p < usable) {
                            val lo = buf[p].toInt() and 0xff
                            val hi = buf[p + 1].toInt()
                            val s = ((hi shl 8) or lo).toShort()
                            samples[i++] = s / 32768f
                            p += 2
                        }
                        asrExecutor.execute { feedAsrStream(samples, sess) }
                    }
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

    /// 在 asrExecutor 单线程上把一块 PCM 喂给同一个流式识别器，并回传累计文字。
    private fun feedAsrStream(samples: FloatArray, sess: Int) {
        if (recordSession != sess || sess == asrFailedSession) return
        try {
            val rec = getRecognizer()
            var stream = asrStream
            if (stream == null || asrStreamSession != sess) {
                stream = rec.createStream()
                asrStream = stream
                asrStreamSession = sess
                lastPartialText = ""
            }
            stream.acceptWaveform(samples, asrSampleRate)
            while (rec.isReady(stream)) rec.decode(stream)
            val text = rec.getResult(stream).text.trim()
            if (text.isNotEmpty() && text != lastPartialText && recordSession == sess) {
                lastPartialText = text
                emitAsrEvent(sess, "partial", text, null)
            }
        } catch (t: Throwable) {
            asrFailedSession = sess
            android.util.Log.e("XgAsr", "streaming decode failed", t)
            emitAsrEvent(
                sess,
                "error",
                "",
                t.message ?: "本机语音转文字暂时不可用",
            )
        }
    }

    private fun emitAsrEvent(
        session: Int,
        type: String,
        text: String,
        message: String?,
    ) {
        runOnUiThread {
            audioMethodChannel?.invokeMethod(
                "onAsrEvent",
                mapOf(
                    "session" to session,
                    "type" to type,
                    "text" to text,
                    "message" to message,
                ),
            )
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

    /**
     * 停止录音：先停麦克风并落盘，再在 asrExecutor 上把流式识别收尾（补 0.1 秒静音 + inputFinished），
     * 发完 final 事件后才回 result，保证 Flutter 拿到 stop 结果时已经拿到最后一句文字。
     */
    private fun stopVoiceRecordingAsync(result: MethodChannel.Result) {
        val ar = audioRecord
        if (ar == null) {
            result.success(0L)
            return
        }
        val path = recordPath
        val sess = recordSession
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
            asrExecutor.execute { releaseAsrStreamForSession(sess) }
            result.success(0L)
            return
        }
        asrExecutor.execute {
            var finalText = ""
            val stream = if (asrStreamSession == sess) asrStream else null
            if (stream != null && recordSession == sess) {
                try {
                    val rec = getRecognizer()
                    // 末尾补 0.1 秒静音，让最后一个字收尾。
                    stream.acceptWaveform(FloatArray(asrSampleRate / 10), asrSampleRate)
                    stream.inputFinished()
                    while (rec.isReady(stream)) rec.decode(stream)
                    finalText = rec.getResult(stream).text.trim()
                    if (finalText.isNotEmpty() && recordSession == sess) {
                        lastPartialText = finalText
                        emitAsrEvent(sess, "final", finalText, null)
                    } else if (recordSession == sess) {
                        emitAsrEvent(sess, "final", lastPartialText, null)
                    }
                } catch (t: Throwable) {
                    android.util.Log.e("XgAsr", "finalize failed", t)
                    if (recordSession == sess) {
                        emitAsrEvent(
                            sess,
                            "error",
                            "",
                            t.message ?: "本机语音转文字暂时不可用",
                        )
                    }
                }
            } else if (recordSession == sess && lastPartialText.isNotEmpty()) {
                emitAsrEvent(sess, "final", lastPartialText, null)
            } else if (recordSession == sess) {
                emitAsrEvent(sess, "final", "", null)
            }
            releaseAsrStreamForSession(sess)
            runOnUiThread { result.success(elapsed) }
        }
    }

    private fun releaseAsrStreamForSession(sess: Int) {
        if (asrStreamSession == sess) {
            val s = asrStream
            asrStream = null
            asrStreamSession = 0
            lastPartialText = ""
            if (s != null) runCatching { s.release() }
        }
    }

    private fun cancelVoiceRecording() {
        val sess = recordSession
        val ar = audioRecord
        recordRunning = false
        audioRecord = null
        sessionCounter += 1
        recordSession = sessionCounter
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
        asrExecutor.execute { releaseAsrStreamForSession(sess) }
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
        if (target.exists() && target.length() > 0 &&
            (expected == null || expected <= 0 || target.length() == expected)
        ) {
            return target
        }
        target.parentFile?.mkdirs()
        val tmp = File(target.parentFile, target.name + ".tmp")
        runCatching { if (tmp.exists()) tmp.delete() }
        assets.open(assetPath).use { input ->
            tmp.outputStream().use { output -> input.copyTo(output, 64 * 1024) }
        }
        if (tmp.length() <= 0L) {
            tmp.delete()
            throw IllegalStateException("asr asset empty: $assetName")
        }
        // 某些真机/ROM 上 available() 与实际解压长度会有偏差，只记日志不再误杀正常资产。
        if (expected != null && expected > 0 && tmp.length() != expected) {
            android.util.Log.w(
                "XgAsr",
                "asset length differs for $assetName: copied=${tmp.length()} expected=$expected",
            )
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
        var lastError: Throwable? = null
        for (attempt in 0 until 2) {
            try {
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
            } catch (t: Throwable) {
                lastError = t
                android.util.Log.e("XgAsr", "load recognizer failed (attempt $attempt)", t)
                // 第一次失败可能是模型文件损坏/半截，清掉重解一次。
                runCatching { File(dir, "model.int8.onnx").delete() }
                runCatching { File(dir, "tokens.txt").delete() }
            }
        }
        throw lastError ?: IllegalStateException("asr init failed")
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
        asrExecutor.execute {
            runCatching { asrStream?.release() }
            asrStream = null
            asrStreamSession = 0
            runCatching { asrRecognizer?.release() }
            asrRecognizer = null
        }
        runCatching { asrExecutor.shutdown() }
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
