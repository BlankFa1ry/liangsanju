import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// V1.1 流式语音转写事件：录音过程中原生每 ~0.1 秒回传一次累计文字。
class VoiceAsrEvent {
  final int session;
  final String type; // partial / final / error
  final String text;
  final String? message;

  const VoiceAsrEvent({
    required this.session,
    required this.type,
    required this.text,
    this.message,
  });

  bool get isPartial => type == 'partial';
  bool get isFinal => type == 'final';
  bool get isError => type == 'error';
}

/// 语音便签（V1.0.1，V1.1 边说边出字）：
/// - 调用 Android 原生录音/回放/离线识别，不引第三方插件；
/// - 录音仅存应用私有目录 voice_notes/，不上传、不联网；单条最长 5 分钟；
/// - 录音中通过 [asrEvents] 实时接收本机小模型识别出的累计文字。
class VoiceNoteService {
  VoiceNoteService._();

  static const MethodChannel _ch = MethodChannel('com.xinguang.xinguang_app/audio');
  static const int maxSeconds = 300;

  static final StreamController<VoiceAsrEvent> _events =
      StreamController<VoiceAsrEvent>.broadcast();
  static bool _handlerInstalled = false;
  static int _session = 0;
  static String? _lastInitError;

  static int get currentSession => _session;
  static String? get lastInitError => _lastInitError;

  static void _ensureHandler() {
    if (_handlerInstalled) return;
    _handlerInstalled = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onAsrEvent') {
        final raw = call.arguments;
        final map = raw is Map ? Map<String, dynamic>.from(raw) : const {};
        _events.add(VoiceAsrEvent(
          session: (map['session'] as num?)?.toInt() ?? 0,
          type: (map['type'] as String?) ?? '',
          text: (map['text'] as String?) ?? '',
          message: map['message'] as String?,
        ));
      }
      return null;
    });
  }

  /// 录音中实时转写事件流；监听即确保原生回调通道已挂好。
  static Stream<VoiceAsrEvent> get asrEvents {
    _ensureHandler();
    return _events.stream;
  }

  /// 预热本机识别模型：首次录音前在后台加载，减少开口后第一句的等待。
  static Future<bool> warmUp() async {
    _ensureHandler();
    try {
      final ok = await _ch.invokeMethod<bool>('warmUpAsr');
      if (ok == true) _lastInitError = null;
      return ok == true;
    } on PlatformException catch (e) {
      _lastInitError = e.message;
      return false;
    } catch (e) {
      _lastInitError = e.toString();
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    try {
      return await _ch.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 开始录音，返回音频文件绝对路径；失败返回 null。
  static Future<String?> start() async {
    _ensureHandler();
    try {
      // 输出文件由原生落在 filesDir/voice_notes/ 下并随结果返回路径。
      final res = await _ch.invokeMethod<dynamic>('startRecording');
      if (res is Map) {
        final path = res['path'] as String?;
        if (path == null || path.isEmpty) return null;
        _session = (res['session'] as num?)?.toInt() ?? 0;
        return path;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 停止录音并返回时长毫秒；原生会在最后一句识别收尾后才返回。
  static Future<int> stop() async {
    try {
      return await _ch
              .invokeMethod<int>('stopRecording')
              .timeout(const Duration(seconds: 15)) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> cancel() async {
    _session = 0;
    try {
      await _ch.invokeMethod<void>('cancelRecording');
    } catch (_) {}
  }

  static Future<bool> play(String path) async {
    try {
      return await _ch.invokeMethod<bool>('play', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopPlay() async {
    try {
      await _ch.invokeMethod<void>('stopPlay').timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  /// V1.0.1 离线语音转文字（录完后的兜底通道）：把 WAV 交给本机小模型，返回中文文本。
  /// 返回 null 表示这台设备上转写失败；空串表示没识别到内容。
  static Future<String?> transcribe(String path) async {
    try {
      final text = await _ch
          .invokeMethod<String>('transcribe', {'path': path})
          .timeout(const Duration(seconds: 120));
      return text?.trim();
    } catch (_) {
      return null;
    }
  }

  static Future<void> delete(String path) async {
    try {
      await _ch.invokeMethod<void>('delete', {'path': path});
    } catch (_) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }
}
