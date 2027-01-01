import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:xinguang_app/core/constants.dart';
import 'package:xinguang_app/core/phase_profile.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/data/ai_service.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/insights_page.dart';
import 'package:xinguang_app/presentation/pages/phase_profile_page.dart';
import 'package:xinguang_app/presentation/pages/settings_page.dart';
import 'package:xinguang_app/presentation/pages/timeline_page.dart';
import 'package:xinguang_app/presentation/providers.dart';

Diary _diary({
  required String id,
  required String content,
  int moodScore = 3,
  int? valence,
  int? arousal,
  List<String> emotions = const [],
  DateTime? createdAt,
}) {
  final now = (createdAt ?? DateTime.now()).millisecondsSinceEpoch;
  return Diary(
    id: id,
    content: content,
    moodScore: moodScore,
    tags: const [],
    emotions: emotions,
    valence: valence,
    arousal: arousal,
    createdAt: now,
    updatedAt: now,
  );
}

AiAnalysis _analysis({
  required String id,
  required String diaryId,
  required int createdAt,
  String empathyText = '听见了，慢慢来。',
}) =>
    AiAnalysis(
      id: id,
      diaryId: diaryId,
      source: 'ai',
      provider: '127.0.0.1',
      model: 'test-model',
      emotionLabel: '平静',
      emotions: const ['calm'],
      valence: 50,
      arousal: 45,
      intensity: 40,
      empathyText: empathyText,
      suggestionText: '喝一口温水',
      riskFlag: 0,
      createdAt: createdAt,
    );

void main() {
  group('V3.8.1 AI 产品上下文与结构化字段', () {
    test('单篇与周报提示词都内置心光产品上下文与边界', () {
      expect(XgConstants.aiProductContext, contains('两三句'));
      expect(XgConstants.aiProductContext, contains('系统标注'));
      expect(XgConstants.aiProductContext, contains('need_support'));
      expect(XgConstants.aiProductContext, contains('不是用户写的话'));
      expect(XgConstants.aiSystemPrompt, contains(XgConstants.aiProductContext));
      expect(XgConstants.weeklyReportPrompt,
          contains(XgConstants.aiProductContext));
    });

    test('真实请求体：系统标注与日记原文分离，周报不再把「需要支持」混入原文', () async {
      final adapter = _CaptureAdapter();
      final config = AiConfig(
        baseUrl: 'https://api.example.com/v1',
        apiKey: 'local-test-key',
        model: 'test-model',
        autoAnalyze: false,
        confirmBeforeUpload: true,
      );
      final service = AiService(adapter: adapter);
      final diary = _diary(
        id: 'd1',
        content: '今天把写完的稿子发给了朋友，心里松了一口气。',
        moodScore: 4,
        emotions: const ['need_support'], // 模拟系统危机标记
        valence: 72,
        arousal: 48,
      );
      final single = await service.analyze(
        diary: diary,
        config: config,
        phaseContext: '【近期心境卡 · 系统统计，非用户原话】近 28 天共 5 篇。',
      );
      expect(single.isRemote, isTrue,
          reason: 'fallback: ${single.fallbackReason}');

      final report = await service.generateWeeklyReport(
        diaries: [diary],
        config: config,
        weekStart: DateTime.now().millisecondsSinceEpoch - 86400000,
        weekEnd: DateTime.now().millisecondsSinceEpoch,
        phaseContext: '【近期心境卡 · 系统统计，非用户原话】近 28 天共 5 篇。',
      );
      expect(report.summary, isNotEmpty);
      expect(adapter.payloads.length, 2);

      final singleMsgs = adapter.payloads[0]['messages'] as List;
      expect((singleMsgs[0]['content'] as String), contains('两三句'));
      final singleUser = singleMsgs[1]['content'] as String;
      expect(singleUser, contains('【系统标注（非用户原话）】'));
      expect(singleUser, contains('【日记原文】'));
      expect(singleUser.indexOf('【系统标注（非用户原话）】'),
          lessThan(singleUser.indexOf('【日记原文】')));
      expect(singleUser, contains('【近期心境卡 · 系统统计，非用户原话】'));

      final weeklyUser =
          (adapter.payloads[1]['messages'] as List)[1]['content'] as String;
      expect(weeklyUser, contains('【统计基准 · 本地精确统计 · 非用户原话 · 不可违背】'));
      expect(weeklyUser, contains('【本周逐篇材料】系统标注与日记原文已分行'));
      final needSupportLine = weeklyUser
          .split('\n')
          .firstWhere((line) => line.contains('需要支持'));
      expect(needSupportLine, contains('系统标注'));
      expect(needSupportLine, isNot(contains('日记原文')));
      expect(weeklyUser, contains('日记原文: 「今天把写完的稿子'));
    });
  });

  group('V3.8.1「这一阶段的你」本地事实源', () {
    test('样本不足不硬编结论，达标后产出非性格标签的白话与心境卡', () {
      final now = DateTime.now();
      final two = [
        _diary(id: 'a', content: '今天很开心', moodScore: 5, valence: 85,
            createdAt: now),
        _diary(id: 'b', content: '今天很平静', moodScore: 3, valence: 50,
            createdAt: now),
      ];
      expect(PhaseProfile.fromDiaries(two).isMature, isFalse);
      expect(PhaseProfile.fromDiaries(two).aiContextCard, isEmpty);

      final five = [
        ...two,
        _diary(id: 'c', content: '下班后和家人吃饭，挺累但安心', moodScore: 4,
            valence: 70, createdAt: now),
        _diary(id: 'd', content: '项目截止，胸口发紧有点焦虑', moodScore: 2,
            valence: 28, arousal: 78, createdAt: now),
        _diary(id: 'e', content: '不想再撑了', moodScore: 1, valence: 15,
            createdAt: now),
      ];
      final profile = PhaseProfile.fromDiaries(five);
      expect(profile.isMature, isTrue);
      expect(profile.diaryCount, 5);
      expect(profile.riskCount, greaterThanOrEqualTo(1));
      expect(profile.summary, contains('不是对你的定义'));
      expect(profile.summary, isNot(contains('性格')));
      expect(profile.aiContextCard, contains('系统统计，非用户原话'));
      expect(profile.aiContextCard, contains('不得据此推断性格'));
      expect(profile.aiContextCard, contains('危机信号'));
    });
  });

  group('V3.8.1 查看解读 / 重新解读 / 历史版本', () {
    testWidgets('已有解读时主按钮为「查看解读」且提供「重新解读」，点开可看详情与历史',
        (tester) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final diary = _diary(id: 'd1', content: '今天很平静');
      final oldA = _analysis(
          id: 'old', diaryId: 'd1', createdAt: now - 10000, empathyText: '旧版回响');
      final newA = _analysis(
          id: 'new', diaryId: 'd1', createdAt: now, empathyText: '新版回响');
      final fake = _FakeState(
        diaries: [diary],
        history: {'d1': [newA, oldA]},
      );
      addTearDown(fake.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: fake,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const Scaffold(body: TimelinePage()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('再看解读'), findsNothing);
      expect(find.text('已有解读'), findsNothing);
      expect(find.text('查看解读'), findsOneWidget);
      expect(find.text('重新解读'), findsOneWidget);

      await tester.ensureVisible(find.text('查看解读'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('查看解读'));
      await tester.pumpAndSettle();
      expect(find.text('情绪回响'), findsOneWidget);
      expect(find.text('新版回响'), findsOneWidget);
      expect(find.text('历史 1'), findsOneWidget);
      await tester.tap(find.text('历史 1'));
      await tester.pumpAndSettle();
      expect(find.text('旧版回响'), findsOneWidget);
    });
  });

  group('V3.8.1 洞察按周合并与设置分类', () {
    testWidgets('周报与当周解读归入同一分组', (tester) async {
      final now = DateTime.now();
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      final report = WeeklyReport(
        id: 'r1',
        weekStart: monday.millisecondsSinceEpoch,
        summary: '本周整体平稳。',
        highlight: '',
        suggestion: '',
        diaryCount: 1,
        averageMood: 3,
        createdAt: now.millisecondsSinceEpoch,
      );
      final analysis = _analysis(
        id: 'a1',
        diaryId: 'd1',
        createdAt: now.millisecondsSinceEpoch,
      );
      final fake = _FakeState(
        diaries: [_diary(id: 'd1', content: '今天很平静')],
        history: {'d1': [analysis]},
        reports: [report],
      );
      addTearDown(fake.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: fake,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const Scaffold(body: InsightsPage()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('这一阶段的你'), findsOneWidget);
      await tester.dragUntilVisible(find.textContaining('周报 + 1 篇解读'), find.byType(ListView).first, const Offset(0, -160));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('周报 + 1 篇解读'), findsOneWidget);
      expect(find.text('本周总结 · 1 篇 · 均分 3.0'), findsOneWidget);
    });

    testWidgets('设置首页 5 个分类可进入二级页，含个性化与关于我', (tester) async {
      final state = AppState()..loading = false;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: XgTheme.light, home: SettingsPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      for (final label in ['AI 与智能', '提醒与小组件', '个性化', '隐私与数据', '关于我']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('个性化'));
      await tester.pumpAndSettle();
      expect(find.text('这一阶段的你'), findsOneWidget);
      expect(find.text('收藏的心语'), findsOneWidget);
      await tester.tap(find.text('这一阶段的你').last);
      await tester.pumpAndSettle();
      expect(find.byType(PhaseProfilePage), findsOneWidget);
      expect(find.textContaining('这不是性格测试'), findsOneWidget);
      expect(find.text('AI 会知道什么'), findsOneWidget);
    });
  });
}

/// 仅覆盖读取接口的测试替身，避免触碰真实 SQLite。
class _FakeState extends AppState {
  final List<Diary> _fakeDiaries;
  final Map<String, List<AiAnalysis>> _fakeHistory;
  final List<WeeklyReport> _fakeReports;

  _FakeState({
    required List<Diary> diaries,
    Map<String, List<AiAnalysis>> history = const {},
    List<WeeklyReport> reports = const [],
  })  : _fakeDiaries = diaries,
        _fakeHistory = history,
        _fakeReports = reports,
        super() {
    loading = false;
  }

  @override
  List<Diary> get diaries => _fakeDiaries;

  @override
  List<Diary> get filteredDiaries => _fakeDiaries;

  @override
  List<AiAnalysis> get analyses => _fakeHistory.values
      .map((l) => l.isEmpty ? null : l.first)
      .whereType<AiAnalysis>()
      .toList();

  @override
  AiAnalysis? analysisFor(String diaryId) {
    final l = _fakeHistory[diaryId];
    return (l == null || l.isEmpty) ? null : l.first;
  }

  @override
  List<AiAnalysis> analysisHistoryFor(String diaryId) =>
      _fakeHistory[diaryId] ?? const [];

  @override
  List<WeeklyReport> get weeklyReports => _fakeReports;
}

/// 捕获真实 Dio 请求体的测试适配器，无需联网即可验证提示词与字段结构。
class _CaptureAdapter implements HttpClientAdapter {
  final List<Map<String, dynamic>> payloads = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = options.data is String
        ? options.data as String
        : jsonEncode(options.data);
    final payload = jsonDecode(body) as Map<String, dynamic>;
    payloads.add(payload);
    final isWeekly = (payload['messages'] as List?)
            ?.any((m) => (m['content'] as String).contains('统计基准')) ??
        false;
    final content = isWeekly
        ? '{"summary":"本周如实记录了这段时间。","highlight":"","suggestion":""}'
        : '{"emotion_label":"平静","emotions":["calm"],"valence":50,"arousal":45,'
            '"intensity":40,"empathy_text":"听见了","suggestion_text":"慢慢来","risk_flag":0}';
    final reply = jsonEncode({
      'choices': [
        {'message': {'content': content}},
      ],
    });
    return ResponseBody.fromString(
      reply,
      200,
      headers: {'content-type': ['application/json; charset=utf-8']},
    );
  }

  @override
  void close({bool force = false}) {}
}
