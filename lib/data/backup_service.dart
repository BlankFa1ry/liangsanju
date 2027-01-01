import 'dart:convert';
import 'dart:math';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// 备份编解码与文件落地：
/// - 明文 JSON 兼容 V1 备份；
/// - 加密备份使用 PBKDF2-HMAC-SHA256(100000 轮) 派生 32 字节密钥 + AES-256-GCM；
/// - Android 通过原生 MethodChannel 直接写入公共 Download 目录。
class BackupService {
  BackupService._();

  static const String formatTag = 'xinguang-encrypted-v1';
  static const MethodChannel _channel =
      MethodChannel('com.xinguang.xinguang_app/files');

  /// 标准 PBKDF2-HMAC-SHA256（crypto 3.x 已移除内置实现，此处自实现）。
  static List<int> _pbkdf2Sha256(
    List<int> password,
    List<int> salt,
    int iterations,
    int dkLen,
  ) {
    final hmac = Hmac(sha256, password);
    const hLen = 32;
    final blockCount = (dkLen / hLen).ceil();
    final dk = <int>[];
    for (var block = 1; block <= blockCount; block++) {
      final be = [
        (block >> 24) & 0xff,
        (block >> 16) & 0xff,
        (block >> 8) & 0xff,
        block & 0xff,
      ];
      var u = hmac.convert([...salt, ...be]).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < hLen; j++) {
          t[j] ^= u[j];
        }
      }
      dk.addAll(t);
    }
    return dk.sublist(0, dkLen);
  }

  static String _deriveKeyBase64(String password, String saltBase64) {
    final salt = base64Decode(saltBase64);
    return base64.encode(
      _pbkdf2Sha256(utf8.encode(password), salt, 100000, 32),
    );
  }

  /// 序列化为明文或加密字符串。
  static String encode(Map<String, Object?> data, {String? password}) {
    final plain = jsonEncode(data);
    final pwd = password?.trim() ?? '';
    if (pwd.isEmpty) return plain;

    final salt = base64.encode(
      List<int>.generate(16, (_) => Random.secure().nextInt(256)),
    );
    final key = enc.Key.fromBase64(_deriveKeyBase64(pwd, salt));
    final iv = enc.IV.fromLength(12);
    final cipher = enc.Encrypter(
      enc.AES(key, mode: enc.AESMode.gcm),
    ).encrypt(plain, iv: iv);
    return jsonEncode({
      'format': formatTag,
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': 100000,
      'salt': salt,
      'iv': iv.base64,
      'cipher': cipher.base64,
    });
  }

  /// 解析明文或加密备份；密码错误或文件损坏时抛出 FormatException。
  static Map<String, Object?> decode(String raw, {String? password}) {
    final trimmed = raw.trim();
    final decoded = jsonDecode(trimmed);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('备份文件格式不正确');
    }
    if (decoded['format'] != formatTag) {
      // 明文 V1/V2 备份
      if (decoded.containsKey('diaries')) return decoded;
      throw const FormatException('不是有效的两三句备份文件');
    }

    final pwd = password?.trim() ?? '';
    if (pwd.isEmpty) {
      throw const FormatException('这是加密备份，请输入备份密码');
    }
    try {
      final key = enc.Key.fromBase64(
        _deriveKeyBase64(pwd, decoded['salt'] as String),
      );
      final iv = enc.IV.fromBase64(decoded['iv'] as String);
      final plain = enc.Encrypter(
        enc.AES(key, mode: enc.AESMode.gcm),
      ).decrypt(enc.Encrypted.fromBase64(decoded['cipher'] as String), iv: iv);
      final data = jsonDecode(plain);
      if (data is! Map<String, dynamic> || !data.containsKey('diaries')) {
        throw const FormatException('备份内容不完整');
      }
      return data;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('密码错误或备份文件已损坏');
    }
  }

  /// 写入 Android 公共 Download 目录；原生通道不可用时回退应用外部目录。
  static Future<String> saveToDownload(String fileName, String content) async {
    try {
      final path = await _channel.invokeMethod<String>(
        'saveToDownload',
        {'fileName': fileName, 'content': content},
      );
      if (path != null && path.isNotEmpty) return path;
    } on PlatformException {
      // 回退到应用外部目录
    } catch (_) {}
    final dir = await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(content, encoding: utf8);
    return file.path;
  }

  /// 选择本地备份文件并读取文本。
  static Future<String?> pickBackupFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.any,
      allowedExtensions: ['json', 'xg'],
    );
    if (files.isEmpty) return null;
    final path = files.first.path;
    if (path == null) return null;
    return File(path).readAsString(encoding: utf8);
  }
}
