import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../core/emotion_model.dart';
import '../core/local_emotion.dart';
import '../domain/entities.dart';

/// AI 调用结果：source='ai' 表示远端成功；'local' 表示已降级为本地估算。
class AiResult {
  final AiAnalysis analysis;
  final String? fallbackReason;

  const AiResult({required this.analysis, this.fallbackReason});

  bool get isRemote => analysis.source == 'ai';
}

/// 兼容 OpenAI Chat Completions 协议的情绪分析服务。
/// 所有异常均被捕获并降级，保证离线或配置错误时应用不崩溃。
class AiService {
  static const Uuid _uuid = Uuid();

  AiService({HttpClientAdapter? adapter}) : _dio = _buildDio(adapter);

  static Dio _buildDio(HttpClientAdapter? adapter) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 25),
        sendTimeout: const Duration(seconds: 12),
        responseType: ResponseType.json,
      ),
    );
    if (adapter != null) dio.httpClientAdapter = adapter;
    return dio;
  }

  final Dio _dio;

  Future<AiResult> analyze({
    required Diary diary,
    required AiConfig config,
    String? phaseContext,
  }) async {
    AiResult fallback(String reason) => AiResult(
          analysis: LocalEmotion.estimate(
            diary.content,
            diary.id,
            moodScore: diary.moodScore,
            selectedEmotions: diary.emotions,
          ),
          fallbackReason: reason,
        );

    if (!config.isConfigured) {
      return fallback('未配置 API 地址或密钥，已使用本地情绪引擎');
    }

    try {
      final response = await _dio.post(
        config.completionsUrl,
        options: Options(
          headers: {
            'Authorization': 'Bearer ${config.apiKey.trim()}',
            'Content-Type': 'application/json',
          },
        ),
        data: {
          'model': config.model.trim().isEmpty
              ? XgConstants.defaultModel
              : config.model.trim(),
          'temperature': 0.3,
          'stream': false,
          'messages': [
            {'role': 'system', 'content': XgConstants.aiSystemPrompt},
            {
              'role': 'user',
              'content': [
                '【系统标注（非用户原话）】自评情绪 ${diary.moodScore}/5；'
                '已选情绪 key=[${diary.emotions.join(",")}]；'
                '二维自评 效价=${diary.valence ?? 50} 唤醒=${diary.arousal ?? 45}',
                if (phaseContext != null && phaseContext.isNotEmpty) phaseContext,
                '【日记原文】\n${diary.content}',
              ].join('\n\n'),
            },
          ],
        },
      );

      final data = response.data;
      final choices = data is Map<String, dynamic>
          ? data['choices'] as List<dynamic>?
          : null;
      if (choices == null || choices.isEmpty) {
        return fallback('接口未返回有效内容，已使用本地情绪引擎');
      }
      final message = choices.first['message'];
      final raw = (message is Map ? message['content'] : null)?.toString() ?? '';
      final parsed = _extractJsonObject(raw);
      if (parsed == null) return fallback('AI 返回格式无法解析，已使用本地情绪引擎');

      final int intensity = ((parsed['intensity'] as num?) ?? 50).toInt().clamp(0, 100);
      final int riskFromAi = (parsed['risk_flag'] as num?)?.toInt() ?? 0;
      final int risk = (riskFromAi == 1 || LocalEmotion.hasCrisisSignal(diary.content))
          ? 1
          : 0;

      final rawEmotions = (parsed['emotions'] as List?)
              ?.map((e) => e.toString().trim())
              .where(EmotionCatalog.byKey.containsKey)
              .toList() ??
          const <String>[];
      final emotions = rawEmotions.isEmpty
          ? (diary.emotions.isEmpty
              ? [EmotionCatalog.fallbackKey(diary.moodScore)]
              : diary.emotions)
          : rawEmotions.take(3).toList();

      final primaryLabel = (parsed['emotion_label'] as String?)?.trim();
      final local = LocalEmotion.estimate(
        diary.content,
        diary.id,
        moodScore: diary.moodScore,
        selectedEmotions: diary.emotions,
      );

      return AiResult(
        analysis: AiAnalysis(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          diaryId: diary.id,
          source: 'ai',
          provider: _providerName(config.baseUrl),
          model: config.model.trim(),
          emotionLabel: (primaryLabel == null || primaryLabel.isEmpty)
              ? EmotionCatalog.labelOf(emotions.first)
              : primaryLabel,
          emotions: emotions,
          valence: ((parsed['valence'] as num?) ?? local.valence ?? 50)
              .toInt()
              .clamp(0, 100),
          arousal: ((parsed['arousal'] as num?) ?? local.arousal ?? 45)
              .toInt()
              .clamp(0, 100),
          intensity: intensity,
          empathyText: (parsed['empathy_text'] as String?)?.trim().isEmpty ?? true
              ? local.empathyText
              : (parsed['empathy_text'] as String).trim(),
          suggestionText: (parsed['suggestion_text'] as String?)?.trim().isEmpty ?? true
              ? local.suggestionText
              : (parsed['suggestion_text'] as String).trim(),
          riskFlag: risk,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      String reason;
      if (status == 401 || status == 403) {
        reason = '接口鉴权失败（$status），已使用本地情绪引擎';
      } else if (status == 404) {
        reason = '接口路径不存在（404），请检查 Base URL';
      } else if (status != null && status >= 500) {
        reason = '服务端异常（$status），已使用本地情绪引擎';
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        reason = '请求超时，已使用本地情绪引擎';
      } else {
        reason = '网络不可用或连接失败，已使用本地情绪引擎';
      }
      return fallback(reason);
    } catch (_) {
      return fallback('分析过程出现异常，已使用本地情绪引擎');
    }
  }

  /// 用户授权下的 AI 周报总结；未配置或失败时给出本地统计周报。
  /// 统计口径由调用方按自然周统一传入，AI 只负责基于同一批日记润色，不自行编造。
  Future<WeeklyReport> generateWeeklyReport({
    required List<Diary> diaries,
    required AiConfig config,
    required int weekStart,
    required int weekEnd,
    String? phaseContext,
  }) async {
    final count = diaries.length;
    final avg = count == 0
        ? 0.0
        : diaries.map((d) => d.moodScore).reduce((a, b) => a + b) / count;
    final now = DateTime.now().millisecondsSinceEpoch;

    WeeklyReport localReport({String? reason}) {
      final emotionCounts = <String, int>{};
      for (final d in diaries) {
        for (final e in d.emotions) {
          emotionCounts[e] = (emotionCounts[e] ?? 0) + 1;
        }
      }
      final top = emotionCounts.entries.isEmpty
          ? '平静'
          : EmotionCatalog.labelOf(
              (emotionCounts.entries.toList()
                    ..sort((a, b) => b.value.compareTo(a.value)))
                  .first
                  .key,
            );
      return WeeklyReport(
        id: _uuid.v4(),
        weekStart: weekStart,
        summary: count == 0
            ? '这一周还没有留下日记，任何时候开始都不晚。'
            : '本周记录了 $count 篇心情，平均自评 ${avg.toStringAsFixed(1)} 分，'
                '最常出现的情绪是「$top」。'
                '${reason == null ? '' : '（$reason，已生成本地统计周报）'}',
        highlight: count == 0
            ? '愿意为自己留出关注情绪的时间，本身就是温柔的开始。'
            : '你坚持把 $count 个瞬间如实写下来，这份觉察值得被看见。',
        suggestion: '下周选一个固定时段，花三分钟记下当天最强烈的一种情绪和它的来处。',
        diaryCount: count,
        averageMood: avg,
        createdAt: now,
      );
    }

    if (!config.isConfigured || count == 0) return localReport();

    final digest = diaries
        .map((d) {
          final dt = DateTime.fromMillisecondsSinceEpoch(d.createdAt);
          final snippet = d.content.length > 80
              ? '${d.content.substring(0, 80)}…'
              : d.content;
          return '[${dt.month}/${dt.day}] 系统标注: 自评${d.moodScore}/5, '
              '情绪标签=[${d.emotions.map(EmotionCatalog.labelOf).join("/")}]'
              '\n          日记原文: 「$snippet」';
        })
        .join('\n');
    final startDate = DateTime.fromMillisecondsSinceEpoch(weekStart);
    final endDate = DateTime.fromMillisecondsSinceEpoch(weekEnd);
    final rangeLabel =
        '${startDate.month}/${startDate.day}–${endDate.month}/${endDate.day}';
    final statsAnchor =
        '【统计基准 · 本地精确统计 · 非用户原话 · 不可违背】'
        '$rangeLabel 共 $count 篇日记，平均自评 ${avg.toStringAsFixed(1)} 分。';

    try {
      final resp = await _dio.post(
        config.completionsUrl,
        options: Options(
          headers: {
            'Authorization': 'Bearer ${config.apiKey.trim()}',
            'Content-Type': 'application/json',
          },
        ),
        data: {
          'model': config.model.trim(),
          'temperature': 0.2,
          'stream': false,
          'messages': [
            {'role': 'system', 'content': XgConstants.weeklyReportPrompt},
            {
              'role': 'user',
              'content': [
                statsAnchor,
                if (phaseContext != null && phaseContext.isNotEmpty) phaseContext,
                '【本周逐篇材料】系统标注与日记原文已分行，禁止把系统标注当成用户原话：\n$digest',
              ].join('\n\n'),
            },
          ],
        },
      );
      final choices = (resp.data is Map<String, dynamic>)
          ? resp.data['choices'] as List<dynamic>?
          : null;
      if (choices == null || choices.isEmpty) return localReport(reason: 'AI 返回为空');
      final raw = (choices.first['message'] is Map
              ? choices.first['message']['content']
              : null)
          ?.toString() ?? '';
      final parsed = _extractJsonObject(raw);
      if (parsed == null) return localReport(reason: 'AI 返回格式异常');
      return WeeklyReport(
        id: _uuid.v4(),
        weekStart: weekStart,
        summary: (parsed['summary'] as String?)?.trim().isEmpty ?? true
            ? localReport().summary
            : (parsed['summary'] as String).trim(),
        highlight: (parsed['highlight'] as String?)?.trim() ?? '',
        suggestion: (parsed['suggestion'] as String?)?.trim() ?? '',
        diaryCount: count,
        averageMood: avg,
        createdAt: now,
      );
    } catch (_) {
      return localReport(reason: '网络不可用');
    }
  }

  /// 连通性测试：仅校验鉴权与模型可用，不发送日记正文。
  Future<String> testConnection(AiConfig config) async {
    if (!config.isConfigured) return '请先填写 Base URL 与 API Key';
    try {
      final resp = await _dio.post(
        config.completionsUrl,
        options: Options(
          headers: {
            'Authorization': 'Bearer ${config.apiKey.trim()}',
            'Content-Type': 'application/json',
          },
        ),
        data: {
          'model': config.model.trim(),
          'max_tokens': 4,
          'messages': [
            {'role': 'user', 'content': 'hi'},
          ],
        },
      );
      final status = resp.statusCode ?? 0;
      return status >= 200 && status < 300 ? '连接成功（HTTP $status）' : '返回 HTTP $status';
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401) return '连接失败：API Key 无效（401）';
      if (status == 404) return '连接失败：接口路径错误（404）';
      return '连接失败：${e.type.name}';
    } catch (e) {
      return '连接失败：$e';
    }
  }

  /// 容错提取 JSON：部分模型会包裹 ```json ... ``` 或附加说明文字。
  Map<String, dynamic>? _extractJsonObject(String raw) {
    final text = raw.trim();
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start == -1 || end <= start) return null;
    try {
      final decoded = jsonDecode(text.substring(start, end + 1));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  String _providerName(String baseUrl) {
    final uri = Uri.tryParse(baseUrl.trim());
    return uri?.host.isEmpty ?? true ? 'custom' : uri!.host;
  }
}
