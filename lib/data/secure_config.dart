import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../domain/entities.dart';

/// 配置持久化：
/// - API Key 存 Android Keystore（flutter_secure_storage），绝不明文入 SQLite。
/// - 非敏感配置与隐私确认标记存 SharedPreferences。
class SecureConfig {
  SecureConfig._();
  static final SecureConfig instance = SecureConfig._();

  static const _keyApiKey = 'xg_api_key';
  static const _keyBaseUrl = 'xg_base_url';
  static const _keyModel = 'xg_model';
  static const _keyAutoAnalyze = 'xg_auto_analyze';
  static const _keyConfirmUpload = 'xg_confirm_upload';
  static const _keyPrivacyAccepted = 'xg_privacy_accepted';
  static const _keyReminderEnabled = 'xg_reminder_enabled';
  static const _keyReminderHour = 'xg_reminder_hour';
  static const _keyReminderMinute = 'xg_reminder_minute';
  static const _keyIncludePhaseProfile = 'xg_include_phase_profile';
  static const _keyThemeKey = 'xg_theme_key';

  // v11 默认使用 AES-GCM + RSA OAEP (Android Keystore) 强安全存储
  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  Future<AiConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final apiKey = await _secure.read(key: _keyApiKey) ?? '';
    return AiConfig(
      baseUrl: prefs.getString(_keyBaseUrl) ?? XgConstants.defaultBaseUrl,
      apiKey: apiKey,
      model: prefs.getString(_keyModel) ?? XgConstants.defaultModel,
      autoAnalyze: prefs.getBool(_keyAutoAnalyze) ?? false,
      confirmBeforeUpload: prefs.getBool(_keyConfirmUpload) ?? true,
      reminderEnabled: prefs.getBool(_keyReminderEnabled) ?? false,
      reminderHour: prefs.getInt(_keyReminderHour) ?? 21,
      reminderMinute: prefs.getInt(_keyReminderMinute) ?? 0,
      includePhaseProfile: prefs.getBool(_keyIncludePhaseProfile) ?? true,
    );
  }

  Future<void> save(AiConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      _secure.write(key: _keyApiKey, value: config.apiKey.trim()),
      prefs.setString(_keyBaseUrl, config.baseUrl.trim()),
      prefs.setString(_keyModel, config.model.trim()),
      prefs.setBool(_keyAutoAnalyze, config.autoAnalyze),
      prefs.setBool(_keyConfirmUpload, config.confirmBeforeUpload),
      prefs.setBool(_keyReminderEnabled, config.reminderEnabled),
      prefs.setInt(_keyReminderHour, config.reminderHour),
      prefs.setInt(_keyReminderMinute, config.reminderMinute),
      prefs.setBool(_keyIncludePhaseProfile, config.includePhaseProfile),
    ]);
  }

  Future<void> saveBaseUrl(String v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBaseUrl, v.trim());
  }

  Future<void> saveModel(String v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyModel, v.trim());
  }

  Future<void> saveApiKey(String v) async {
    await _secure.write(key: _keyApiKey, value: v.trim());
  }

  Future<void> saveAutoAnalyze(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoAnalyze, v);
  }

  Future<void> saveConfirmUpload(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyConfirmUpload, v);
  }

  Future<bool> isPrivacyAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyPrivacyAccepted) ?? false;
  }

  Future<void> acceptPrivacy() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyPrivacyAccepted, true);
  }

  Future<void> clearApiKey() async {
    await _secure.delete(key: _keyApiKey);
  }

  /// V3.8.2：颜色主题键（非敏感偏好，存 SharedPreferences）。
  Future<String> loadThemeKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyThemeKey) ?? 'sage';
  }

  Future<void> saveThemeKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeKey, key);
  }
}
