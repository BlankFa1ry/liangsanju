import 'package:material_ui/material_ui.dart';

/// 一套完整的低刺激配色方案（V3.8.2 个性化颜色主题）。
class XgThemePreset {
  final String key;
  final String label;
  final String subtitle;
  final Color background;
  final Color surface;
  final Color primary;
  final Color primarySoft;
  final Color textMain;
  final Color textSub;
  final Color divider;
  final Color danger;
  final Color warning;
  final List<Color> moodColors;
  final bool dark;

  const XgThemePreset({
    required this.key,
    required this.label,
    required this.subtitle,
    required this.background,
    required this.surface,
    required this.primary,
    required this.primarySoft,
    required this.textMain,
    required this.textSub,
    required this.divider,
    required this.danger,
    required this.warning,
    required this.moodColors,
    this.dark = false,
  });
}

/// 两三句视觉主题：低刺激、温暖、克制的情绪陪伴风格。
/// V3.8.2：配色从编译期常量改为运行时可切换，所有 XgTheme.* 引用自动跟随。
class XgTheme {
  static const String defaultKey = 'sage';

  static const List<XgThemePreset> presets = [
    XgThemePreset(
      key: 'sage',
      label: '晨雾青',
      subtitle: '默认 · 安静温和的草木色',
      background: Color(0xFFFAF7F2),
      surface: Color(0xFFFFFFFF),
      primary: Color(0xFF3F7568),
      primarySoft: Color(0xFFE6F1ED),
      textMain: Color(0xFF2F3A38),
      textSub: Color(0xFF5C6B66),
      divider: Color(0xFFEDE8E0),
      danger: Color(0xFFA84E42),
      warning: Color(0xFF9C631F),
      moodColors: [
        Color(0xFF7A8FA6),
        Color(0xFF9B8FA6),
        Color(0xFF5B9A8B),
        Color(0xFFE0A458),
        Color(0xFFE07A5F),
      ],
    ),
    XgThemePreset(
      key: 'apricot',
      label: '暖杏日',
      subtitle: '暖陶土 · 像午后晒过的被子',
      background: Color(0xFFFBF6F0),
      surface: Color(0xFFFFFFFF),
      primary: Color(0xFFA45A40),
      primarySoft: Color(0xFFF9EAE2),
      textMain: Color(0xFF3A322E),
      textSub: Color(0xFF6E625B),
      divider: Color(0xFFEFE6DE),
      danger: Color(0xFFA84E42),
      warning: Color(0xFF9C631F),
      moodColors: [
        Color(0xFF7E8FA3),
        Color(0xFFA48BA0),
        Color(0xFFC4785B),
        Color(0xFFE2A24D),
        Color(0xFFDD7353),
      ],
    ),
    XgThemePreset(
      key: 'mist',
      label: '暮蓝雾',
      subtitle: '清透蓝 · 雨后的安静空气',
      background: Color(0xFFF5F7FA),
      surface: Color(0xFFFFFFFF),
      primary: Color(0xFF45688F),
      primarySoft: Color(0xFFE5EDF6),
      textMain: Color(0xFF2C3540),
      textSub: Color(0xFF5A6775),
      divider: Color(0xFFE4E9F0),
      danger: Color(0xFFA84E42),
      warning: Color(0xFF9C631F),
      moodColors: [
        Color(0xFF6B83A3),
        Color(0xFF948CA8),
        Color(0xFF5D7FA8),
        Color(0xFFDEA45C),
        Color(0xFFDC7C62),
      ],
    ),
    XgThemePreset(
      key: 'night',
      label: '墨夜静',
      subtitle: '深色 · 关灯后也不刺眼',
      background: Color(0xFF1D2226),
      surface: Color(0xFF262D32),
      primary: Color(0xFF8CBDB0),
      primarySoft: Color(0xFF2C3B3A),
      textMain: Color(0xFFE9ECEB),
      textSub: Color(0xFFA9B5B2),
      divider: Color(0xFF364046),
      danger: Color(0xFFE08A7A),
      warning: Color(0xFFE0B070),
      moodColors: [
        Color(0xFF93AFCB),
        Color(0xFFB5A1C4),
        Color(0xFF8CBDB0),
        Color(0xFFE4BC82),
        Color(0xFFE79A85),
      ],
      dark: true,
    ),
  ];

  static XgThemePreset current = presets.first;

  static Color get background => current.background;
  static Color get surface => current.surface;
  static Color get primary => current.primary;
  static Color get primarySoft => current.primarySoft;
  static Color get textMain => current.textMain;
  static Color get textSub => current.textSub;
  static Color get divider => current.divider;
  static Color get danger => current.danger;
  static Color get warning => current.warning;
  static List<Color> get moodColors => current.moodColors;

  /// 主色底上的前景色：浅色主题用白字，深色主题用深底字，保证 WCAG AA ≥ 4.5:1。
  static Color get onPrimary => current.dark ? background : Colors.white;

  /// 按钮 4px 实色底边：主色压暗 15%，色相不变（「可按压」的厚度，不是模糊阴影）。
  static Color get primaryLip =>
      Color.lerp(current.primary, const Color(0xFF000000), 0.15)!;

  /// 金色奖励色（来自 N4 图标四角星，全主题统一语义）：只用于星星点亮、连续、里程碑。
  /// 浅色主题取值对米白底 3.3:1（图形 ≥3:1）；深色主题对深底 ≈9:1。
  static Color get accentGold =>
      current.dark ? const Color(0xFFE2BE72) : const Color(0xFFB0812A);

  /// 金色文字专用：浅色 #8C6A22 对米白底 4.7:1（AA）；深色 #E2BE72。
  static Color get accentGoldText =>
      current.dark ? const Color(0xFFE2BE72) : const Color(0xFF8C6A22);

  /// 金底：里程碑卡、徽章、星星光晕底。
  static Color get accentGoldSoft =>
      current.dark ? const Color(0xFF3A3324) : const Color(0xFFF3E7CE);

  /// 暖琥珀点缀色：写后庆祝纸屑等节日场景的第二强调色。
  static Color get accentAmber =>
      current.dark ? const Color(0xFFE6B26A) : const Color(0xFFD08A3C);

  /// 派生柔色：今日心语卡渐变暖调，夜间不会发白发黄。
  static Color get warmSoft =>
      warning.withValues(alpha: current.dark ? 0.10 : 0.14);

  /// 搜索命中高亮底色。
  static Color get highlightBg =>
      warning.withValues(alpha: current.dark ? 0.26 : 0.20);

  /// 纸感固定色：分享卡与「给医生看的一页纸」固定米白纸面（不随主题变），保证导出观感一致。
  static const Color paperBg = Color(0xFFFAF7F2);
  static const Color paperInk = Color(0xFF2F3A38);
  static const Color paperSub = Color(0xFF5C6B66);
  static const Color paperLine = Color(0xFFEDE8E0);
  static const Color paperBrand = Color(0xFF3F7568);

  /// 月历未记录格底色。
  static Color get unrecordedBg =>
      current.dark ? surface.withValues(alpha: 0.65) : divider.withValues(alpha: 0.75);

  /// 字号 token（V3.8.4）：最小 11，说明 12，正文 14，小节 16，页面 20，大数字 28。
  static const double fontCaption = 11;
  static const double fontLabel = 12;
  static const double fontBodySm = 13;
  static const double fontBody = 14;
  static const double fontBodyLg = 15;
  static const double fontButton = 15;
  static const double fontSectionTitle = 16;
  static const double fontPageTitle = 20;
  static const double fontBigNumber = 28;
  /// 分享卡主句字号：3:4 竖图 24，1:1 方图 22。
  static const double fontShare3x4 = 24;
  static const double fontShare1x1 = 22;

  /// 圆角 token（V3.8.4）：内部容器 12、按钮/输入 14、卡片 16、弹层顶 24、胶囊 999。
  static const double radiusSmall = 12;
  static const double radiusButton = 14;
  static const double radiusCard = 16;
  static const double radiusSheet = 24;
  static const double radiusPill = 999;

  /// 切换配色；返回是否找到了对应主题。
  static bool apply(String key) {
    for (final preset in presets) {
      if (preset.key == key) {
        current = preset;
        return true;
      }
    }
    current = presets.first;
    return false;
  }

  static XgThemePreset presetOf(String key) {
    for (final preset in presets) {
      if (preset.key == key) return preset;
    }
    return presets.first;
  }

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: current.dark ? Brightness.dark : Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          surface: background,
          primary: primary,
          brightness: current.dark ? Brightness.dark : Brightness.light,
        ),
        scaffoldBackgroundColor: background,
        appBarTheme: AppBarTheme(
          backgroundColor: background,
          foregroundColor: textMain,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: textMain,
            fontSize: fontPageTitle,
            fontWeight: FontWeight.w600,
          ),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusCard),
            side: BorderSide(color: divider, width: 1),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 2,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusButton),
            borderSide: BorderSide(color: divider),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusButton),
            borderSide: BorderSide(color: divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusButton),
            borderSide: BorderSide(color: primary, width: 1.5),
          ),
          hintStyle: TextStyle(color: textSub, fontSize: fontBody),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: onPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusButton),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
          ),
        ),
      );

  static Color moodColor(int score) {
    final i = score.clamp(1, 5) - 1;
    return moodColors[i];
  }
}
