import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:xinguang_app/core/theme.dart';
import 'package:xinguang_app/domain/entities.dart';
import 'package:xinguang_app/presentation/pages/settings_detail_page.dart';
import 'package:xinguang_app/presentation/pages/stats_page.dart';
import 'package:xinguang_app/presentation/providers.dart';
import 'package:xinguang_app/presentation/widgets/analyze_dialog.dart';
import 'package:xinguang_app/presentation/widgets/circumplex_chart.dart';
import 'package:xinguang_app/presentation/widgets/emotion_picker.dart';
import 'package:xinguang_app/presentation/widgets/mood_calendar.dart';
import 'package:xinguang_app/presentation/widgets/xg_star_icon.dart';

double _luminance(Color c) {
  double chan(double raw) {
    final s = raw > 1 ? raw / 255.0 : raw;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * chan(c.r) + 0.7152 * chan(c.g) + 0.0722 * chan(c.b);
}

double _contrast(Color a, Color b) {
  final l = _luminance(a);
  final m = _luminance(b);
  return (math.max(l, m) + 0.05) / (math.min(l, m) + 0.05);
}

List<String> _presentationSources() => Directory('lib/presentation')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .toList();

Diary _diary({
  required String id,
  required String content,
  int moodScore = 3,
  int? valence,
  int? arousal,
  DateTime? createdAt,
}) {
  final now = (createdAt ?? DateTime.now()).millisecondsSinceEpoch;
  return Diary(
    id: id,
    content: content,
    moodScore: moodScore,
    valence: valence,
    arousal: arousal,
    tags: const [],
    createdAt: now,
    updatedAt: now,
  );
}

EmotionPicker _picker({bool autoDetected = true}) => EmotionPicker(
      contentCtrl: TextEditingController(),
      moodScore: 4,
      macroKey: null,
      selected: const {'joy'},
      valence: 82,
      arousal: 70,
      onMacroChanged: (_) {},
      onEmotionsChanged: (_) {},
      onValenceChanged: (_) {},
      onArousalChanged: (_) {},
      autoDetected: autoDetected,
    );

void main() {
  tearDown(() => XgTheme.apply(XgTheme.defaultKey));

  group('V3.8.4 M1/M2 主题色与 WCAG AA 对比度', () {
    test('presentation 层不再有硬编码色与 Colors.white', () {
      final sources = _presentationSources();
      for (final src in sources) {
        expect(src, isNot(contains('Color(0x')),
            reason: '存在硬编码颜色，应改用 XgTheme 派生色');
        expect(src, isNot(contains('Colors.white')),
            reason: '存在写死白色前景，应改用 XgTheme.onPrimary');
      }
    });

    test('四套主题主色/警告/危险底与前景对比度均 ≥ 4.5:1', () {
      final buffer = StringBuffer()
        ..writeln('主题  前景  主色  警告  危险  (WCAG AA ≥ 4.5:1)');
      for (final preset in XgTheme.presets) {
        XgTheme.apply(preset.key);
        final fg = XgTheme.onPrimary;
        final cp = _contrast(preset.primary, fg);
        final cw = _contrast(preset.warning, fg);
        final cd = _contrast(preset.danger, fg);
        buffer.writeln(
          '${preset.key.padRight(8)} '
          '${preset.dark ? '深底字' : '白字'} '
          '${cp.toStringAsFixed(2)} ${cw.toStringAsFixed(2)} ${cd.toStringAsFixed(2)}',
        );
        expect(cp, greaterThanOrEqualTo(4.5), reason: '${preset.key} 主色对比度不足');
        expect(cw, greaterThanOrEqualTo(4.5), reason: '${preset.key} 警告对比度不足');
        expect(cd, greaterThanOrEqualTo(4.5), reason: '${preset.key} 危险对比度不足');
        expect(_contrast(preset.textMain, preset.background),
            greaterThanOrEqualTo(4.5), reason: '${preset.key} 正文对比度不足');
        expect(_contrast(preset.textSub, preset.surface),
            greaterThanOrEqualTo(4.5), reason: '${preset.key} 次要文字对比度不足');
      }
      // ignore: avoid_print
      print(buffer.toString());
    });

    test('派生色随主题切换，夜间主题不发白发黄', () {
      XgTheme.apply('sage');
      final lightWarm = XgTheme.warmSoft;
      final lightUnrecorded = XgTheme.unrecordedBg;
      final lightHighlight = XgTheme.highlightBg;

      XgTheme.apply('night');
      expect(XgTheme.light.brightness, Brightness.dark);
      expect(XgTheme.onPrimary, XgTheme.background);
      Color blended(Color c) =>
          Color.lerp(XgTheme.background, c, c.a / 255.0)!;
      expect(blended(XgTheme.warmSoft).computeLuminance(), lessThan(0.25),
          reason: '夜间心语卡渐变不应出现发白亮块');
      expect(blended(XgTheme.unrecordedBg).computeLuminance(), lessThan(0.25),
          reason: '夜间月历未记录格不应发白');
      expect(blended(XgTheme.highlightBg).computeLuminance(), lessThan(0.35));
      expect(XgTheme.warmSoft, isNot(equals(lightWarm)));
      expect(XgTheme.unrecordedBg, isNot(equals(lightUnrecorded)));
      expect(XgTheme.highlightBg, isNot(equals(lightHighlight)));
    });

    testWidgets('月历未记录格随主题切换为派生底色', (tester) async {
      tester.view.physicalSize = const Size(1080, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final now = DateTime.now();
      final diaries = [
        _diary(id: '1', content: '开心', moodScore: 4, createdAt: now),
      ];
      for (final key in ['sage', 'night']) {
        XgTheme.apply(key);
        await tester.pumpWidget(
          MaterialApp(
            theme: XgTheme.light,
            home: Scaffold(
              body: SingleChildScrollView(
                child: MoodCalendar(diaries: diaries, initialMonth: now),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final colors = tester
            .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
            .map((c) => (c.decoration as BoxDecoration?)?.color)
            .toList();
        expect(colors, contains(XgTheme.unrecordedBg),
            reason: '$key 主题未记录格应使用派生底色');
        expect(colors, isNot(contains(const Color(0xFFF0EDE8))));
      }
    });
  });

  group('V3.8.4 M3 白话文案', () {
    test('presentation 面向用户的字符串不再出现心理学英文术语', () {
      final re = RegExp(r"'[^'\n]*(Valence|Arousal|Plutchik|Russell)[^'\n]*'|"
          r'"[^"\n]*(Valence|Arousal|Plutchik|Russell)[^"\n]*"');
      for (final src in _presentationSources()) {
        expect(re.hasMatch(src), isFalse,
            reason: 'presentation 字符串含专业术语');
      }
      // 情绪说明文案虽定义在 core，但直接展示在情绪选择器展开区。
      final model = File('lib/core/emotion_model.dart').readAsStringSync();
      expect(RegExp(r"psych: '[^'\n]*(Plutchik|Russell|Valence|Arousal)[^'\n]*'")
          .hasMatch(model), isFalse, reason: '展示给用户的情绪说明含专业术语');
    });

    testWidgets('情绪坐标图、统计页、情绪选择器改为白话', (tester) async {
      tester.view.physicalSize = const Size(1080, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = _FakeState(diaries: const []);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    CircumplexChart(
                      diaries: [
                        _diary(id: '1', content: '开心', valence: 82, arousal: 70),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _picker(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('情绪坐标图'), findsOneWidget);
      expect(find.text('8 种基本情绪分布'), findsNothing);
      expect(find.textContaining('紧绷'), findsWidgets);
      expect(find.textContaining('平静'), findsWidgets);
      await tester.tap(find.textContaining('情绪体系与坐标说明'));
      await tester.pumpAndSettle();
      expect(find.textContaining('愉悦度 82 / 100 · 身体节奏 70 / 100'), findsOneWidget);
      expect(find.textContaining('Russell'), findsNothing);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: const Scaffold(body: StatsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('8 种基本情绪分布'), findsOneWidget);
      expect(find.text('Plutchik 情绪频次'), findsNothing);
    });
  });

  group('V3.8.4 M4/M5/M6 字号、圆角与无障碍', () {
    test('字号与圆角全部使用 token，无散落字面量', () {
      for (final src in _presentationSources()) {
        expect(RegExp(r'fontSize:[ ]*[0-9]').hasMatch(src), isFalse,
            reason: '仍有字号字面量');
        expect(RegExp(r'circular\([0-9]+\)').hasMatch(src), isFalse,
            reason: '仍有圆角字面量');
      }
      expect(XgTheme.fontCaption, 11);
      expect(XgTheme.fontLabel, 12);
      expect(XgTheme.fontBody, 14);
      expect(XgTheme.fontSectionTitle, 16);
      expect(XgTheme.fontPageTitle, 20);
      expect(XgTheme.fontBigNumber, 28);
      expect({
        XgTheme.radiusSmall,
        XgTheme.radiusButton,
        XgTheme.radiusCard,
        XgTheme.radiusPill,
      }, {14.0, 20.0, 26.0, 999.0});
    });

    test('无小于 48 的 minimumSize 与 shrinkWrap', () {
      for (final src in _presentationSources()) {
        expect(src.contains('Size(0, 40)'), isFalse);
        expect(src.contains('minimumSize: Size.zero'), isFalse);
        expect(src.contains('MaterialTapTargetSize.shrinkWrap'), isFalse);
      }
      expect(XgTheme.light.textButtonTheme.style?.minimumSize?.resolve({}),
          const Size(48, 48));
      expect(XgTheme.light.filledButtonTheme.style?.minimumSize?.resolve({}),
          const Size(48, 48));
    });

    testWidgets('情绪选择器带语义标签且情绪 chip 最小高度 48', (tester) async {
      tester.view.physicalSize = const Size(1080, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: _PickerHost()),
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('开心，已选')), findsWidgets);
      expect(
        find.ancestor(
          of: find.text('开心'),
          matching: find.byType(Semantics),
        ),
        findsWidgets,
      );
      final chips = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .where((c) => c.constraints?.minHeight == 48)
          .toList();
      expect(chips, isNotEmpty, reason: '情绪 chip 应满足 48dp 最小触摸高度');
      handle.dispose();
    });

    testWidgets('图表与解读弹层主要按钮带语义标签', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      final state = _FakeState(diaries: const []);
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: XgTheme.light,
            home: Scaffold(
              body: CircumplexChart(
                diaries: [
                  _diary(id: '1', content: '开心', valence: 82, arousal: 70),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('情绪坐标图，横轴从不悦到愉悦，纵轴从平静到激动，共 1 个记录点'),
        findsOneWidget,
      );

      showAnalysisDetailDialog(
        tester.element(find.byType(Scaffold)),
        AiAnalysis(
          id: 'a1',
          diaryId: 'd1',
          source: 'local',
          provider: '',
          model: '',
          emotionLabel: '开心',
          emotions: const ['joy'],
          valence: 82,
          arousal: 70,
          intensity: 70,
          empathyText: '听见了',
          suggestionText: '慢慢来',
          riskFlag: 0,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
        onReanalyze: () async {},
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('重新解读这篇日记'), findsOneWidget);
      expect(find.bySemanticsLabel('收下这份解读'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('收下这份解读'));
      await tester.pumpAndSettle();
      semanticsHandle.dispose();
    });

    testWidgets('四套主题下核心页面在窄屏不溢出', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final state = _FakeState(diaries: const []);
      for (final preset in XgTheme.presets) {
        XgTheme.apply(preset.key);
        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: XgTheme.light,
              home: const SettingsDetailPage(
                  section: SettingsSection.personalization),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${preset.key} 主题溢出');
      }
    });
  });

  group('V3.8.4 M7/M8 图表与品牌星标', () {
    testWidgets('情绪坐标图有象限淡底与白话轴标签', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: CircumplexChart(
              diaries: [
                _diary(id: '1', content: '开心', valence: 82, arousal: 70),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.text('不悦'), findsOneWidget);
      expect(find.text('愉悦'), findsOneWidget);
      expect(find.text('平静'), findsWidgets);
      expect(find.text('激动'), findsOneWidget);
    });

    testWidgets('洞察 Tab 使用与图标同源的四角星', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: XgTheme.light,
          home: Scaffold(
            body: Center(
              child: XgStarIcon(size: 24, color: XgTheme.primary, filled: true),
            ),
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      await tester.pumpAndSettle();
      expect(find.byType(XgStarIcon), findsOneWidget);
      expect(find.bySemanticsLabel('星标'), findsOneWidget);
      handle.dispose();
      final shell = File('lib/presentation/app_shell.dart').readAsStringSync();
      expect(shell.contains('XgStarIcon'), isTrue);
      expect(shell.contains("Icons.auto_awesome"), isFalse);
      expect(shell.contains("label: '洞察'"), isTrue);
    });
  });
}

class _PickerHost extends StatefulWidget {
  const _PickerHost();

  @override
  State<_PickerHost> createState() => _PickerHostState();
}

class _PickerHostState extends State<_PickerHost> {
  @override
  Widget build(BuildContext context) => _picker(autoDetected: false);
}

class _FakeState extends AppState {
  final List<Diary> _fakeDiaries;
  String _theme;

  _FakeState({required List<Diary> diaries})
      : _fakeDiaries = diaries,
        _theme = XgTheme.defaultKey {
    loading = false;
  }

  @override
  List<Diary> get diaries => _fakeDiaries;

  @override
  List<Diary> get filteredDiaries => _fakeDiaries;

  @override
  String get themeKey => _theme;

  @override
  Future<void> setTheme(String key) async {
    XgTheme.apply(key);
    _theme = XgTheme.current.key;
    notifyListeners();
  }
}
