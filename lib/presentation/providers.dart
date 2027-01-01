import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../core/diary_filter.dart';
import '../core/keyword_extractor.dart';
import '../core/phase_profile.dart';
import '../core/quote_selector.dart';
import '../core/theme.dart';
import '../data/affirmation_service.dart';
import '../data/ai_service.dart';
import '../data/backup_service.dart';
import '../data/db_helper.dart';
import '../data/locale_service.dart';
import '../data/notification_service.dart';
import '../data/quote_favorites.dart';
import '../data/secure_config.dart';
import '../domain/entities.dart';

/// 全局应用状态：统一编排本地存储、AI 分析、加密备份、提醒与心语。
class AppState extends ChangeNotifier {
  final DbHelper _db = DbHelper.instance;
  final SecureConfig _config = SecureConfig.instance;
  final AiService _ai = AiService();
  final Uuid _uuid = const Uuid();

  List<Diary> _diaries = [];
  /// V3.8.1：同一篇日记保留最近若干版解读，对外仍只暴露最新一条。
  final Map<String, List<AiAnalysis>> _analysisHistory = {};
  List<WeeklyReport> _weeklyReports = [];
  List<PersonalQuote> _personalQuotes = [];
  PhaseProfile _phaseProfile = PhaseProfile.empty(diaryCount: 0);
  AiConfig _aiConfig = const AiConfig(
    baseUrl: '',
    apiKey: '',
    model: XgConstants.defaultModel,
    autoAnalyze: false,
    confirmBeforeUpload: true,
  );

  bool loading = true;
  bool analyzing = false;
  int? moodFilter;
  String? tagFilter;
  String? emotionFilter;
  String searchQuery = '';
  String? lastNotice;
  String todayQuote = '今天也请温柔地对待自己。';
  Locale locale = LocaleService.current;
  String themeKey = XgTheme.defaultKey;
  List<String> favoriteQuotes = const [];
  String? pinnedQuote;

  List<Diary> get diaries => _diaries;
  List<WeeklyReport> get weeklyReports => _weeklyReports;
  List<PersonalQuote> get personalQuotes => _personalQuotes;
  List<String> get personalQuoteTexts =>
      _personalQuotes.map((e) => e.text).toList();

  PersonalQuote? personalQuoteFor(String diaryId) {
    for (final q in _personalQuotes) {
      if (q.diaryId == diaryId) return q;
    }
    return null;
  }

  /// 是否有任一筛选/搜索条件生效。
  bool get hasActiveFilter =>
      moodFilter != null ||
      (tagFilter?.isNotEmpty ?? false) ||
      (emotionFilter?.isNotEmpty ?? false) ||
      searchQuery.trim().isNotEmpty;

  List<Diary> get filteredDiaries => DiaryFilter.apply(
        _diaries,
        query: searchQuery,
        moodScore: moodFilter,
        tag: tagFilter,
        emotion: emotionFilter,
      );

  /// 每篇只取最新一条解读，避免历史版本污染洞察页的「逐篇解读回看」。
  List<AiAnalysis> get analyses => _analysisHistory.values
      .map((list) => list.isEmpty ? null : list.first)
      .whereType<AiAnalysis>()
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  PhaseProfile get phaseProfile => _phaseProfile;

  AiConfig get aiConfig => _aiConfig;
  AiAnalysis? analysisFor(String diaryId) {
    final list = _analysisHistory[diaryId];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  /// 同一篇日记的历史解读（最新在前），供「查看解读」详情里切换回看。
  List<AiAnalysis> analysisHistoryFor(String diaryId) =>
      List<AiAnalysis>.unmodifiable(_analysisHistory[diaryId] ?? const []);

  List<String> get allTags {
    final set = <String>{};
    for (final d in _diaries) {
      set.addAll(d.tags);
    }
    return set.toList()..sort();
  }

  Future<void> initialize() async {
    // 平台服务初始化失败不得阻断 loadAll()，否则主页面会一直停在 loading。
    try {
      await NotificationService.init();
    } catch (_) {}
    try {
      await AffirmationService.init();
      todayQuote = AffirmationService.todayQuote;
      pinnedQuote = AffirmationService.pinnedQuote;
      favoriteQuotes = await QuoteFavorites.load();
    } catch (_) {}
    await loadAll();
    locale = await LocaleService.init();
    themeKey = await _config.loadThemeKey();
    XgTheme.apply(themeKey);
    notifyListeners();
    // 双向校准：确保 Flutter 配置与原生闹钟状态一致，避免「开关已关但闹钟还在」。
    try {
      final native = await NotificationService.status();
      final nativeEnabled = native['enabled'] as bool?;
      if (_aiConfig.reminderEnabled && nativeEnabled == false) {
        await NotificationService.scheduleDaily(
          hour: _aiConfig.reminderHour,
          minute: _aiConfig.reminderMinute,
        );
      } else if (!_aiConfig.reminderEnabled && nativeEnabled == true) {
        await NotificationService.cancel();
      }
    } catch (_) {}
  }

  Future<void> loadAll() async {
    loading = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _db.queryDiaries(),
        _config.load(),
        _db.queryAnalysesWithDiary(),
        _db.queryWeeklyReports(),
        _db.queryPersonalQuotes(),
      ]);
      _diaries = results[0] as List<Diary>;
      _aiConfig = results[1] as AiConfig;
      final rows = results[2] as List<Map<String, Object?>>;
      _analysisHistory.clear();
      for (final r in rows) {
        final item = AiAnalysis.fromMap(r);
        _analysisHistory
            .putIfAbsent(item.diaryId, () => [])
            .add(item);
      }
      for (final list in _analysisHistory.values) {
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      }
      _weeklyReports = results[3] as List<WeeklyReport>;
      _personalQuotes = results[4] as List<PersonalQuote>;
      _phaseProfile = PhaseProfile.fromDiaries(_diaries);
      try {
        await AffirmationService.setPersonalQuotes(personalQuoteTexts);
      } catch (_) {}
    } catch (_) {
      lastNotice = '本地数据读取失败，请重启应用';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<Diary> saveDiary({
    String? id,
    required String content,
    required int moodScore,
    required List<String> tags,
    List<String> emotions = const [],
    int? valence,
    int? arousal,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final diary = Diary(
      id: id ?? _uuid.v4(),
      content: content.trim(),
      moodScore: moodScore.clamp(1, 5),
      tags: tags,
      emotions: emotions,
      valence: valence,
      arousal: arousal,
      createdAt: now,
      updatedAt: now,
    );
    if (id == null) {
      await _db.insertDiary(diary);
    } else {
      await _db.updateDiary(diary);
    }
    await loadAll();
    return diary;
  }

  Future<void> deleteDiary(String id) async {
    await _db.deleteDiary(id);
    await loadAll();
  }

  // ── 笔记 → 自有心语（V3.4）──
  /// 把某篇笔记里的一句设为/更新为心语；同一篇笔记只保留一条自有心语。
  Future<PersonalQuote> savePersonalQuote({
    required String diaryId,
    required String text,
  }) async {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length < QuoteSelector.minLength ||
        clean.length > QuoteSelector.maxLength) {
      throw ArgumentError('心语需 ${QuoteSelector.minLength}~${QuoteSelector.maxLength} 个字');
    }
    final existing = personalQuoteFor(diaryId);
    final quote = PersonalQuote(
      id: existing?.id ?? _uuid.v4(),
      diaryId: diaryId,
      text: clean,
      createdAt: existing?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
    );
    if (existing == null) {
      await _db.insertPersonalQuote(quote);
    } else {
      await _db.updatePersonalQuote(quote);
    }
    await loadAll();
    return quote;
  }

  Future<void> deletePersonalQuote(String id) async {
    await _db.deletePersonalQuote(id);
    await loadAll();
  }

  Future<void> removePersonalQuoteForDiary(String diaryId) async {
    final quote = personalQuoteFor(diaryId);
    if (quote != null) await deletePersonalQuote(quote.id);
  }

  Future<AiResult> analyzeDiary(Diary diary) async {
    analyzing = true;
    notifyListeners();
    try {
      final result = await _ai.analyze(
        diary: diary,
        config: _aiConfig,
        phaseContext:
            _aiConfig.includePhaseProfile && _phaseProfile.aiContextCard.isNotEmpty
                ? _phaseProfile.aiContextCard
                : null,
      );
      await _db.saveAnalysisVersioned(result.analysis);
      _analysisHistory
          .putIfAbsent(diary.id, () => [])
          .insert(0, result.analysis);
      final kept = _analysisHistory[diary.id]!;
      if (kept.length > 5) kept.removeRange(5, kept.length);
      return result;
    } finally {
      analyzing = false;
      notifyListeners();
    }
  }

  Future<void> updateConfig(AiConfig config) async {
    await _config.save(config);
    _aiConfig = config;
    notifyListeners();
  }

  /// V3.8.2：切换颜色主题并落盘，通知整应用重建。
  Future<void> setTheme(String key) async {
    XgTheme.apply(key);
    themeKey = XgTheme.current.key;
    await _config.saveThemeKey(themeKey);
    notifyListeners();
  }

  Future<String> testConnection(AiConfig config) => _ai.testConnection(config);

  // ── 提醒 ──
  Future<String> setReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    final hhmm = '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    if (enabled) {
      try {
        final ok = await NotificationService.requestPermission();
        if (!ok) {
          return '通知权限未开启，请点「通知系统设置」允许后重试';
        }
        final next = await NotificationService.scheduleDaily(
          hour: hour,
          minute: minute,
        );
        await updateConfig(
          _aiConfig.copyWith(
            reminderEnabled: true,
            reminderHour: hour,
            reminderMinute: minute,
          ),
        );
        if (next <= 0) {
          return '已开启每天 $hhmm 提醒，但闹钟排定失败，请点「重新校准定时闹钟」';
        }
        return '已设置每天 $hhmm 提醒，下次 ${_formatNext(next)}';
      } catch (e) {
        return '开启提醒失败：$e';
      }
    } else {
      try {
        await NotificationService.cancel();
      } catch (_) {}
      await updateConfig(_aiConfig.copyWith(reminderEnabled: false));
      return '已关闭每日提醒';
    }
  }

  static String _formatNext(int millis) {
    final t = DateTime.fromMillisecondsSinceEpoch(millis);
    return '${t.month}月${t.day}日 ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<Map<String, dynamic>> reminderStatus() =>
      NotificationService.status();

  /// 设置页即时自检：弹一条测试通知并返回权限诊断结论。
  Future<String> sendTestReminder() async {
    try {
      final enabled = await NotificationService.areNotificationsEnabled();
      if (!enabled) {
        return '系统通知权限未开启，请到「通知设置」中允许两三句发送通知';
      }
      await NotificationService.showTestNotification();
      final exact = await NotificationService.canScheduleExact();
      final status = await NotificationService.status();
      final next = status['nextTrigger'] as int? ?? 0;
      final nextText = next > 0 ? '；下次 ${_formatNext(next)}' : '';
      return exact
          ? '测试提醒已发送；精确闹钟已授权$nextText'
          : '测试提醒已发送；将用时钟闹钟保障定时$nextText（建议关闭电池优化）';
    } catch (e) {
      return '测试提醒发送失败：$e';
    }
  }

  Future<void> openNotificationSettings() =>
      NotificationService.openSettings();

  Future<bool> openExactAlarmSettings() =>
      NotificationService.openExactAlarmSettings();

  Future<bool> openBatteryOptimizationSettings() =>
      NotificationService.openBatteryOptimizationSettings();

  // ── 心语 ──
  Future<String> nextQuote() async {
    todayQuote = await AffirmationService.nextQuote();
    pinnedQuote = AffirmationService.pinnedQuote;
    notifyListeners();
    return todayQuote;
  }

  Future<void> refreshDailyQuote() async {
    todayQuote = await AffirmationService.pickDaily();
    pinnedQuote = AffirmationService.pinnedQuote;
    notifyListeners();
  }

  bool get isTodayQuoteFavorite => favoriteQuotes.contains(todayQuote);
  bool get isTodayQuotePinned =>
      pinnedQuote != null && pinnedQuote == todayQuote;
  bool get isTodayQuotePersonal => personalQuoteTexts.contains(todayQuote);

  Future<void> toggleFavoriteQuote([String? quote]) async {
    final q = quote ?? todayQuote;
    favoriteQuotes = await QuoteFavorites.toggle(q);
    if (pinnedQuote != null && !favoriteQuotes.contains(pinnedQuote)) {
      pinnedQuote = null;
      todayQuote = await AffirmationService.pinQuote(null);
    }
    notifyListeners();
  }

  Future<void> pinQuote(String? quote) async {
    pinnedQuote = await AffirmationService.pinQuote(quote);
    if (pinnedQuote != null) {
      if (!favoriteQuotes.contains(pinnedQuote)) {
        favoriteQuotes = await QuoteFavorites.toggle(pinnedQuote!);
      }
      todayQuote = pinnedQuote!;
    } else {
      todayQuote = await AffirmationService.pickDaily();
    }
    notifyListeners();
  }

  // ── 统计 ──
  Future<List<DailyMood>> dailyStats(int days) =>
      _db.dailyMoodStats(limit: days);

  Future<Map<int, int>> moodDistribution() => _db.moodDistribution();

  Future<Map<String, int>> emotionDistribution() =>
      _db.emotionDistribution();

  Map<String, int> keywordCloud({int topN = 30}) =>
      KeywordExtractor.extract(_diaries.map((d) => d.content).toList(), topN: topN);

  /// 连续记录天数（从今天或昨天往前推）。
  int get streakDays {
    if (_diaries.isEmpty) return 0;
    final days = _diaries
        .map((d) => DateTime(
              d.createdTime.year,
              d.createdTime.month,
              d.createdTime.day,
            ))
        .toSet();
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// 近 30 天活跃记录热力图（返回每天篇数）。
  Map<DateTime, int> get heatmap30Days {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 29));
    final map = <DateTime, int>{};
    for (final d in _diaries) {
      final day = DateTime(
        d.createdTime.year,
        d.createdTime.month,
        d.createdTime.day,
      );
      if (!day.isBefore(start)) {
        map[day] = (map[day] ?? 0) + 1;
      }
    }
    return map;
  }

  /// 写作时段分布（0~23 时）。
  Map<int, int> get writingHourDistribution {
    final map = <int, int>{};
    for (final d in _diaries) {
      final h = d.createdTime.hour;
      map[h] = (map[h] ?? 0) + 1;
    }
    return map;
  }

  // ── 周报 ──
  /// 按自然周（周一 00:00 ~ 周日 23:59）统计并生成周报，同周重复生成会覆盖旧版。
  Future<WeeklyReport> generateWeeklyReport() async {
    final now = DateTime.now();
    final weekday = now.weekday; // 1=周一
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: weekday - 1));
    final weekStart = monday.millisecondsSinceEpoch;
    final weekEnd = monday
        .add(const Duration(days: 7))
        .subtract(const Duration(milliseconds: 1))
        .millisecondsSinceEpoch;
    final diaries = await _db.weekDiaries(
      weekStart: weekStart,
      weekEnd: weekEnd,
    );
    final report = await _ai.generateWeeklyReport(
      diaries: diaries,
      config: _aiConfig,
      weekStart: weekStart,
      weekEnd: weekEnd,
      phaseContext:
          _aiConfig.includePhaseProfile && _phaseProfile.aiContextCard.isNotEmpty
              ? _phaseProfile.aiContextCard
              : null,
    );
    await _db.saveWeeklyReport(report);
    await loadAll();
    return report;
  }

  Future<void> deleteWeeklyReport(String id) async {
    await _db.deleteWeeklyReport(id);
    await loadAll();
  }

  // ── 备份与恢复 ──
  Future<String> exportBackup({String? password}) async {
    final data = await _db.exportAll();
    final encoded = BackupService.encode(data, password: password);
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll('-', '')
        .replaceAll(':', '')
        .substring(0, 15);
    final ext = (password == null || password.trim().isEmpty) ? 'json' : 'xg';
    final fileName = 'xinguang_backup_$stamp.$ext';
    final path = await BackupService.saveToDownload(fileName, encoded);
    return path;
  }

  Future<void> shareBackup({String? password}) async {
    final data = await _db.exportAll();
    final encoded = BackupService.encode(data, password: password);
    final ext = (password == null || password.trim().isEmpty) ? 'json' : 'xg';
    final file = File(
      '${(await getTemporaryDirectory()).path}/xinguang_backup.$ext',
    );
    await file.writeAsString(encoded, encoding: utf8);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, name: '两三句备份.$ext')],
        subject: '两三句情绪日记备份',
      ),
    );
  }

  Future<String?> pickBackupFileText() => BackupService.pickBackupFile();

  /// 返回成功导入的日记条数。
  Future<int> importBackupString(
    String raw, {
    String? password,
    bool replace = false,
  }) async {
    final data = BackupService.decode(raw, password: password);
    final count = await _db.importBackup(data, replace: replace);
    await loadAll();
    return count;
  }

  Future<void> clearAllData() async {
    await _db.clearAllData();
    await loadAll();
  }

  void setMoodFilter(int? value) {
    moodFilter = value;
    notifyListeners();
  }

  void setTagFilter(String? value) {
    tagFilter = value;
    notifyListeners();
  }

  void setEmotionFilter(String? value) {
    emotionFilter = value;
    notifyListeners();
  }

  void setSearchQuery(String value) {
    searchQuery = value;
    notifyListeners();
  }

  void clearFilters() {
    moodFilter = null;
    tagFilter = null;
    emotionFilter = null;
    searchQuery = '';
    notifyListeners();
  }
}
