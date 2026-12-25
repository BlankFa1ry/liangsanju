import 'dart:convert';

/// 核心领域实体，与 SQLite 表结构一一对应（V2：Plutchik 情绪 + Russell 二维坐标）。

class Diary {
  final String id;
  final String content;
  final int moodScore; // 1~5
  final List<String> tags;
  final List<String> emotions; // Plutchik 及复合状态 key
  final int? valence; // Russell 效价 0~100
  final int? arousal; // Russell 唤醒 0~100
  final int createdAt; // Unix 毫秒
  final int updatedAt;

  const Diary({
    required this.id,
    required this.content,
    required this.moodScore,
    required this.tags,
    this.emotions = const [],
    this.valence,
    this.arousal,
    required this.createdAt,
    required this.updatedAt,
  });

  DateTime get createdTime =>
      DateTime.fromMillisecondsSinceEpoch(createdAt);

  Map<String, Object?> toMap() => {
        'id': id,
        'content': content,
        'mood_score': moodScore,
        'tags': jsonEncode(tags),
        'emotions': jsonEncode(emotions),
        'valence': valence,
        'arousal': arousal,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory Diary.fromMap(Map<String, Object?> map) => Diary(
        id: map['id'] as String,
        content: map['content'] as String,
        moodScore: (map['mood_score'] as num).toInt(),
        tags: _decodeList(map['tags']),
        emotions: _decodeList(map['emotions']),
        valence: (map['valence'] as num?)?.toInt(),
        arousal: (map['arousal'] as num?)?.toInt(),
        createdAt: (map['created_at'] as num).toInt(),
        updatedAt: (map['updated_at'] as num).toInt(),
      );

  Diary copyWith({
    String? content,
    int? moodScore,
    List<String>? tags,
    List<String>? emotions,
    int? valence,
    int? arousal,
  }) =>
      Diary(
        id: id,
        content: content ?? this.content,
        moodScore: moodScore ?? this.moodScore,
        tags: tags ?? this.tags,
        emotions: emotions ?? this.emotions,
        valence: valence ?? this.valence,
        arousal: arousal ?? this.arousal,
        createdAt: createdAt,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );

  static List<String> _decodeList(Object? raw) {
    if (raw == null || raw.toString().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is List) return decoded.map((e) => e.toString()).toList();
    } catch (_) {}
    return const [];
  }
}

class AiAnalysis {
  final String id;
  final String diaryId;
  final String source; // 'ai' | 'local'
  final String provider;
  final String model;
  final String emotionLabel;
  final List<String> emotions; // Plutchik 及复合状态 key
  final int? valence;
  final int? arousal;
  final int intensity; // 0~100
  final String empathyText;
  final String suggestionText;
  final int riskFlag; // 0 | 1
  final int createdAt;

  const AiAnalysis({
    required this.id,
    required this.diaryId,
    required this.source,
    required this.provider,
    required this.model,
    required this.emotionLabel,
    this.emotions = const [],
    this.valence,
    this.arousal,
    required this.intensity,
    required this.empathyText,
    required this.suggestionText,
    required this.riskFlag,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'diary_id': diaryId,
        'source': source,
        'provider': provider,
        'model': model,
        'emotion_label': emotionLabel,
        'emotions': jsonEncode(emotions),
        'valence': valence,
        'arousal': arousal,
        'intensity': intensity,
        'empathy_text': empathyText,
        'suggestion_text': suggestionText,
        'risk_flag': riskFlag,
        'created_at': createdAt,
      };

  factory AiAnalysis.fromMap(Map<String, Object?> map) => AiAnalysis(
        id: map['id'] as String,
        diaryId: map['diary_id'] as String,
        source: map['source'] as String,
        provider: (map['provider'] as String?) ?? '',
        model: (map['model'] as String?) ?? '',
        emotionLabel: (map['emotion_label'] as String?) ?? '未知',
        emotions: Diary._decodeList(map['emotions']),
        valence: (map['valence'] as num?)?.toInt(),
        arousal: (map['arousal'] as num?)?.toInt(),
        intensity: (map['intensity'] as num?)?.toInt() ?? 0,
        empathyText: (map['empathy_text'] as String?) ?? '',
        suggestionText: (map['suggestion_text'] as String?) ?? '',
        riskFlag: (map['risk_flag'] as num?)?.toInt() ?? 0,
        createdAt: (map['created_at'] as num).toInt(),
      );
}

/// 用户自配的 AI 接口参数（API Key 不在此实体中持久化到 SQLite）。
class AiConfig {
  final String baseUrl;
  final String apiKey;
  final String model;
  final bool autoAnalyze;
  final bool confirmBeforeUpload;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final bool includePhaseProfile; // V3.8.1：授权 AI 时是否附带「这一阶段的你」本地统计卡

  const AiConfig({
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    required this.autoAnalyze,
    required this.confirmBeforeUpload,
    this.reminderEnabled = false,
    this.reminderHour = 21,
    this.reminderMinute = 0,
    this.includePhaseProfile = true,
  });

  bool get isConfigured =>
      baseUrl.trim().isNotEmpty && apiKey.trim().isNotEmpty;

  AiConfig copyWith({
    String? baseUrl,
    String? apiKey,
    String? model,
    bool? autoAnalyze,
    bool? confirmBeforeUpload,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    bool? includePhaseProfile,
  }) =>
      AiConfig(
        baseUrl: baseUrl ?? this.baseUrl,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
        autoAnalyze: autoAnalyze ?? this.autoAnalyze,
        confirmBeforeUpload: confirmBeforeUpload ?? this.confirmBeforeUpload,
        reminderEnabled: reminderEnabled ?? this.reminderEnabled,
        reminderHour: reminderHour ?? this.reminderHour,
        reminderMinute: reminderMinute ?? this.reminderMinute,
        includePhaseProfile: includePhaseProfile ?? this.includePhaseProfile,
      );

  /// 归一化为 chat/completions 完整地址。
  String get completionsUrl {
    var url = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (url.endsWith('/chat/completions')) return url;
    return '$url/chat/completions';
  }
}

/// 统计页用的每日情绪聚合。
class DailyMood {
  final DateTime day;
  final double average;
  final double averageValence;
  final int count;

  const DailyMood({
    required this.day,
    required this.average,
    this.averageValence = 50,
    required this.count,
  });
}

/// 用户从自己的笔记里选出的「心语」（V3.4）：进入今日心语与桌面组件随机池。
class PersonalQuote {
  final String id;
  final String diaryId;
  final String text;
  final int createdAt;

  const PersonalQuote({
    required this.id,
    required this.diaryId,
    required this.text,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'diary_id': diaryId,
        'text': text,
        'created_at': createdAt,
      };

  factory PersonalQuote.fromMap(Map<String, Object?> map) => PersonalQuote(
        id: map['id'] as String,
        diaryId: map['diary_id'] as String,
        text: (map['text'] as String?) ?? '',
        createdAt: (map['created_at'] as num).toInt(),
      );
}

/// AI 周报总结（仅在用户显式授权后生成）。
class WeeklyReport {
  final String id;
  final int weekStart; // 周一零点时间戳
  final String summary;
  final String highlight;
  final String suggestion;
  final int diaryCount;
  final double averageMood;
  final int createdAt;

  const WeeklyReport({
    required this.id,
    required this.weekStart,
    required this.summary,
    required this.highlight,
    required this.suggestion,
    required this.diaryCount,
    required this.averageMood,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'week_start': weekStart,
        'summary': summary,
        'highlight': highlight,
        'suggestion': suggestion,
        'diary_count': diaryCount,
        'average_mood': averageMood,
        'created_at': createdAt,
      };

  factory WeeklyReport.fromMap(Map<String, Object?> map) => WeeklyReport(
        id: map['id'] as String,
        weekStart: (map['week_start'] as num).toInt(),
        summary: (map['summary'] as String?) ?? '',
        highlight: (map['highlight'] as String?) ?? '',
        suggestion: (map['suggestion'] as String?) ?? '',
        diaryCount: (map['diary_count'] as num?)?.toInt() ?? 0,
        averageMood: (map['average_mood'] as num?)?.toDouble() ?? 0,
        createdAt: (map['created_at'] as num).toInt(),
      );
}
