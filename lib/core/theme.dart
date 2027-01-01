import 'package:material_ui/material_ui.dart';

/// 一套完整的低刺激配色方案（V3.8.2 个性化颜色主题；V1.0.1 清新化重调）。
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

/// 两三句视觉主题（V1.0.1「晨雾青白」）：
/// 极浅冷青白渐变底 + 纯白大圆角卡 + 唯一青绿强调色；四套主题同源派生。
class XgTheme {
  static const String defaultKey = 'sage';

  static const List<XgThemePreset> presets = [
    XgThemePreset(
      key: 'sage',
      label: '晨雾青',
      subtitle: '默认 · 清透冷青白',
      background: Color(0xFFF2F7F5),
      surface: Color(0xFFFFFFFF),
      primary: Color(0xFF1F7A6A),
      primarySoft: Color(0xFFE1F2ED),
      textMain: Color(0xFF17211F),
      textSub: Color(0xFF61716D),
      divider: Color(0xFFE7EFEC),
      danger: Color(0xFFA84E42),
      warning: Color(0xFF9C631F),
      moodColors: [
        Color(0xFF7A8FA6),
        Color(0xFF9B8FA6),
        Color(0xFF2E8B78),
        Color(0xFFE0A458),
        Color(0xFFE07A5F),
      ],
    ),
    XgThemePreset(
      key: 'apricot',
      label: '暖杏日',
      subtitle: '暖陶土 · 像午后晒过的被子',
      background: Color(0xFFFBF5F0),
      surface: Color(0xFFFFFFFF),
      primary: Color(0xFFA4553B),
      primarySoft: Color(0xFFF9E9E1),
      textMain: Color(0xFF2B2421),
      textSub: Color(0xFF72645D),
      divider: Color(0xFFF0E6DE),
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
      background: Color(0xFFF1F6FA),
      surface: Color(0xFFFFFFFF),
      primary: Color(0xFF2F6C9C),
      primarySoft: Color(0xFFE0EEF8),
      textMain: Color(0xFF17242F),
      textSub: Color(0xFF5B6E7E),
      divider: Color(0xFFE2EBF2),
      danger: Color(0xFFA84E42),
      warning: Color(0xFF9C631F),
      moodColors: [
        Color(0xFF6B83A3),
        Color(0xFF948CA8),
        Color(0xFF3E7CA8),
        Color(0xFFDEA45C),
        Color(0xFFDC7C62),
      ],
    ),
    XgThemePreset(
      key: 'night',
      label: '墨夜静',
      subtitle: '深色 · 关灯后也不刺眼',
      background: Color(0xFF141B1D),
      surface: Color(0xFF1D2628),
      primary: Color(0xFF6FD3BE),
      primarySoft: Color(0xFF1F3A36),
      textMain: Color(0xFFEAF2F0),
      textSub: Color(0xFF9AAEA9),
      divider: Color(0xFF2B383A),
      danger: Color(0xFFE08A7A),
      warning: Color(0xFFE0B070),
      moodColors: [
        Color(0xFF93AFCB),
        Color(0xFFB5A1C4),
        Color(0xFF6FD3BE),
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

  /// 页面渐变底（V1.0.1）：顶部极浅青雾 → 底部近白。
  static Color get bgTop => current.dark
      ? Color.lerp(current.background, current.primary, 0.08)!
      : Color.lerp(current.background, current.primarySoft, 0.55)!;
  static Color get bgBottom => current.dark
      ? current.background
      : Color.lerp(current.background, surface, 0.55)!;

  /// 纯白大圆角卡的极轻投影（不用重阴影）。
  static Color get cardShadow =>
      current.dark ? const Color(0x00000000) : primary.withValues(alpha: 0.07);

  /// 卡片描边：浅色主题纯白卡无描边；深色主题保留极细线。
  static Color get cardBorder =>
      current.dark ? divider : surface.withValues(alpha: 0.0);

  /// 屏内玻璃胶囊底与描边。
  static Color get glass => current.dark
      ? surface.withValues(alpha: 0.86)
      : surface.withValues(alpha: 0.72);
  static Color get glassBorder => current.dark
      ? Colors.white.withValues(alpha: 0.08)
      : surface.withValues(alpha: 0.95);

  /// 浅灰圆角底座（图标底、未选中控件底）。
  static Color get chipBg =>
      current.dark ? surface : Color.lerp(background, primarySoft, 0.35)!;

  /// 主色底上的前景色：浅色主题用白字，深色主题用深底字，保证 WCAG AA ≥ 4.5:1。
  static Color get onPrimary => current.dark ? background : Colors.white;

  /// 兼容旧引用：V1.0.1 起按钮改为扁平胶囊，不再绘制厚底边。
  static Color get primaryLip =>
      Color.lerp(current.primary, const Color(0xFF000000), 0.15)!;

  /// 金色奖励色（来自 N4 图标四角星）：只用于星星点亮、连续、里程碑。
  static Color get accentGold =>
      current.dark ? const Color(0xFFE2BE72) : const Color(0xFFB0812A);

  static Color get accentGoldText =>
      current.dark ? const Color(0xFFE2BE72) : const Color(0xFF8C6A22);

  static Color get accentGoldSoft =>
      current.dark ? const Color(0xFF3A3324) : const Color(0xFFF3E7CE);

  /// 暖琥珀点缀色：写后庆祝纸屑等节日场景的第二强调色。
  static Color get accentAmber =>
      current.dark ? const Color(0xFFE6B26A) : const Color(0xFFD08A3C);

  static Color get warmSoft =>
      warning.withValues(alpha: current.dark ? 0.10 : 0.14);

  static Color get highlightBg =>
      warning.withValues(alpha: current.dark ? 0.26 : 0.20);

  /// 纸感固定色：分享卡与「给医生看的一页纸」固定米白纸面。
  static const Color paperBg = Color(0xFFFAF7F2);
  static const Color paperInk = Color(0xFF2F3A38);
  static const Color paperSub = Color(0xFF5C6B66);
  static const Color paperLine = Color(0xFFEDE8E0);
  static const Color paperBrand = Color(0xFF3F7568);

  static Color get unrecordedBg =>
      current.dark ? surface.withValues(alpha: 0.65) : divider.withValues(alpha: 0.75);

  /// 字号 token：最小 11，说明 12，正文 14，小节 16，大标题 32，大数字 28。
  static const double fontCaption = 11;
  static const double fontLabel = 12;
  static const double fontBodySm = 13;
  static const double fontBody = 14;
  static const double fontBodyLg = 15;
  static const double fontButton = 15;
  static const double fontSectionTitle = 16;
  static const double fontPageTitle = 20;
  static const double fontDisplay = 32;
  static const double fontBigNumber = 28;
  static const double fontShare3x4 = 24;
  static const double fontShare1x1 = 22;

  /// 圆角 token（V1.0.1 四档）：小元素 12、输入框 16、卡片 24、弹层 28、胶囊 999。
  static const double radiusSmall = 12;
  static const double radiusButton = 16;
  static const double radiusCard = 24;
  static const double radiusSheet = 28;
  static const double radiusPill = 999;

  /// 页面左右统一留白。
  static const double gutter = 16;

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
          surface: surface,
          primary: primary,
          brightness: current.dark ? Brightness.dark : Brightness.light,
        ),
        scaffoldBackgroundColor: background,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          foregroundColor: textMain,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: textMain,
            fontSize: fontSectionTitle,
            fontWeight: FontWeight.w700,
          ),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          margin: const EdgeInsets.symmetric(horizontal: gutter, vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusCard),
            side: BorderSide(color: cardBorder, width: 1),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusButton),
            borderSide: BorderSide(color: Colors.transparent),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusButton),
            borderSide: BorderSide(color: Colors.transparent),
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
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusPill),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: primary,
            side: BorderSide(color: divider),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusPill),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: primary,
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusPill),
            ),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusCard),
          ),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(radiusSheet),
            ),
          ),
        ),
      );

  static Color moodColor(int score) {
    final i = score.clamp(1, 5) - 1;
    return moodColors[i];
  }
}
