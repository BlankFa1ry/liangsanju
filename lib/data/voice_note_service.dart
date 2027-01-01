import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// 语音便签（V1.0.1）：调用 Android 原生录音/回放，不引第三方插件。
/// 录音仅存应用私有目录 voice_notes/，不上传、不联网；单条最长 5 分钟。
class VoiceNoteService {
  VoiceNoteService._();

  static const MethodChannel _ch = MethodChannel('com.xinguang.xinguang_app/audio');
  static const int maxSeconds = 300;

  static Future<bool> requestPermission() async {
    try {
      return await _ch.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 开始录音，返回音频文件绝对路径；失败返回 null。
  static Future<String?> start() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final voiceDir = Directory('${dir.path}/voice_notes');
      if (!await voiceDir.exists()) await voiceDir.create(recursive: true);
      final path =
          '${voiceDir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.wav';
      final ok = await _ch.invokeMethod<bool>('startRecording', {'path': path});
      return ok == true ? path : null;
    } catch (_) {
      return null;
    }
  }

  /// 停止录音并返回时长毫秒；失败返回 0。
  static Future<int> stop() async {
    try {
      return await _ch.invokeMethod<int>('stopRecording') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> cancel() async {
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

  /// V1.0.1 离线语音转文字：把刚录的 WAV 交给本机小模型，返回中文文本。
  /// 返回 null 表示这台设备上转写失败（模型没装上、ABI 不支持等）；空串表示没识别到内容。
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
