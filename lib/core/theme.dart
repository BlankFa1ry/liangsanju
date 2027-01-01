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
      label: '晨雾流光',
      subtitle: '默认 · 通透玻璃晨雾',
      background: Color(0xFFE6F5F0),
      surface: Color(0xFFF7FCFA),
      primary: Color(0xFF1A7C6C),
      primarySoft: Color(0xFFD2F1E7),
      textMain: Color(0xFF10302A),
      textSub: Color(0xFF3F655E),
      divider: Color(0xFFD8EBE5),
      danger: Color(0xFFA84E42),
      warning: Color(0xFF9C631F),
      moodColors: [
        Color(0xFF6F86A3),
        Color(0xFF9A8FB0),
        Color(0xFF2E917E),
        Color(0xFFE0A04E),
        Color(0xFFDD765C),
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

  /// 页面渐变底（V1.1 晨雾流光）：四段式清透晨雾渐变，四角再叠柔光晕。
  static Color get bgTop => current.dark
      ? Color.lerp(current.background, current.primary, 0.08)!
      : Color.lerp(current.background, current.surface, 0.25)!;
  static Color get bgBottom => current.dark
      ? current.background
      : Color.lerp(current.background, current.surface, 0.72)!;

  static bool get isDark => current.dark;

  /// 晨雾流光背景四段色（浅色）：青绿 → 雾青白 → 近白 → 淡天蓝。
  static List<Color> get backdropColors => current.dark
      ? [
          Color.lerp(current.background, current.primary, 0.06)!,
          current.background,
          Color.lerp(current.background, current.surface, 0.28)!,
          current.background,
        ]
      : const [
          Color(0xFFD6F2EA),
          Color(0xFFE9F8F4),
          Color(0xFFF5FBFA),
          Color(0xFFE8F4FA),
        ];

  /// 四角晨雾光晕：青绿 / 天蓝 / 暖黄 / 淡紫。
  static Color get haloMint => current.dark
      ? current.primary.withValues(alpha: 0.20)
      : const Color(0x9450D6BA);
  static Color get haloSky => current.dark
      ? current.primary.withValues(alpha: 0.14)
      : const Color(0x5C74C8F6);
  static Color get haloSun => current.dark
      ? current.warning.withValues(alpha: 0.12)
      : const Color(0x57FFDE8C);
  static Color get haloLilac => current.dark
      ? Color.lerp(current.primary, current.moodColors[1], 0.5)!
          .withValues(alpha: 0.14)
      : const Color(0x47A098F2);

  /// 玻璃内容卡（L1）：52% 白 + 顶部内高光 + 1px 白边。
  static Color get cardFill => current.dark
      ? current.surface.withValues(alpha: 0.72)
      : const Color(0x85FFFFFF);
  static Color get cardTop => current.dark
      ? current.surface.withValues(alpha: 0.86)
      : const Color(0xA6FFFFFF);
  static Color get cardStroke => current.dark
      ? current.textMain.withValues(alpha: 0.10)
      : const Color(0xD1FFFFFF);

  /// 主卡（通栏/重点卡）玻璃渐变与高光边。
  static List<Color> get heroGradient => current.dark
      ? [
          current.primarySoft.withValues(alpha: 0.86),
          current.surface.withValues(alpha: 0.72),
          Color.lerp(current.surface, current.primarySoft, 0.35)!
              .withValues(alpha: 0.82),
        ]
      : const [
          Color(0xD6CBF1E7),
          Color(0x94FFFFFF),
          Color(0xCCDDF3FA),
        ];
  static Color get heroBorder => current.dark
      ? current.textMain.withValues(alpha: 0.14)
      : const Color(0xEBFFFFFF);

  /// 纯白大圆角卡的极轻投影（不用重阴影）。
  static Color get cardShadow =>
      current.dark ? const Color(0x33000000) : primary.withValues(alpha: 0.08);

  /// 卡片描边：浅色主题用高光白边；深色主题保留极细线。
  static Color get cardBorder =>
      current.dark ? divider : const Color(0xD1FFFFFF);

  /// 屏内玻璃胶囊底与描边（L3 底栏：55% 白 + 白边）。
  static Color get glass => current.dark
      ? surface.withValues(alpha: 0.82)
      : const Color(0x8CFFFFFF);
  static Color get glassBorder => current.dark
      ? textMain.withValues(alpha: 0.10)
      : const Color(0xE0FFFFFF);

  /// 弹层 / 底部抽屉（L2）：86% 雾白底。
  static Color get sheetBg => current.dark
      ? surface.withValues(alpha: 0.94)
      : const Color(0xDCF4FCF9);
  static Color get sheetBorder => current.dark
      ? textMain.withValues(alpha: 0.10)
      : const Color(0xE6FFFFFF);

  /// 浅灰圆角底座（图标底、未选中控件底）：白玻璃底。
  static Color get chipBg =>
      current.dark ? surface.withValues(alpha: 0.72) : const Color(0x85FFFFFF);

  /// 输入框填充。
  static Color get inputFill =>
      current.dark ? surface.withValues(alpha: 0.70) : const Color(0x8CFFFFFF);

  /// 主按钮青绿渐变。
  static List<Color> get primaryGradient => current.dark
      ? [current.primary, Color.lerp(current.primary, surface, 0.28)!]
      : const [Color(0xFF229684), Color(0xFF157565)];

  /// 呼吸球玻璃球体。
  static List<Color> get breathGradient => current.dark
      ? [current.primary.withValues(alpha: 0.34), current.primarySoft]
      : const [Color(0xD9EAFBF5), Color(0x99C9F0E4)];

  /// 图标瓦片五组低饱和色（前：底；后：前景）。
  static Color get tileMintBg => current.dark
      ? current.primarySoft
      : const Color(0xFFD6F2E9);
  static Color get tileMintFg => current.dark ? current.primary : const Color(0xFF1F8A78);
  static Color get tileLemonBg => current.dark
      ? current.warning.withValues(alpha: 0.20)
      : const Color(0xFFFFF3C4);
  static Color get tileLemonFg => current.dark ? current.warning : const Color(0xFFA97712);
  static Color get tilePeachBg => current.dark
      ? current.danger.withValues(alpha: 0.18)
      : const Color(0xFFFFE4D8);
  static Color get tilePeachFg => current.dark ? current.danger : const Color(0xFFC66B45);
  static Color get tileSkyBg => current.dark
      ? current.primary.withValues(alpha: 0.18)
      : const Color(0xFFDCEFFB);
  static Color get tileSkyFg => current.dark ? current.primary : const Color(0xFF2E7AA6);
  static Color get tileLilacBg => current.dark
      ? current.moodColors[1].withValues(alpha: 0.18)
      : const Color(0xFFEAE3FA);
  static Color get tileLilacFg =>
      current.dark ? current.moodColors[1] : const Color(0xFF7358B8);

  /// 日历语义色：已记录 = 心情色填充 + 同色实心圆点；未记录 = 中性白玻璃底、无圆点。
  static Color get recordedCellFill => current.dark
      ? primary.withValues(alpha: 0.22)
      : const Color(0x8CFFFFFF);
  static Color get recordedLegendFill =>
      current.dark ? primary.withValues(alpha: 0.24) : primarySoft;

  /// 主色底上的前景色：浅色主题用白字，深色主题用深底字，保证 WCAG AA ≥ 4.5:1。
  static Color get onPrimary => current.dark ? background : Colors.white;

  /// 兼容旧引用：V1.0.1 起按钮改为扁平胶囊，不再绘制厚底边。
  static Color get primaryLip =>
      Color.lerp(current.primary, const Color(0xFF000000), 0.15)!;

  /// 金色奖励色（来自 N4 图标四角星）：只用于星星点亮、连续、里程碑。
  static Color get accentGold =>
      current.dark ? const Color(0xFFE2BE72) : const Color(0xFFB0812A);

  static Color get accentGoldText =>
      current.dark ? const Color(0xFFE2BE72) : const Color(0xFF87661F);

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
      current.dark ? surface.withValues(alpha: 0.55) : const Color(0x70FFFFFF);

  /// 字号 token：最小 11，说明 12，正文 14，小节 16，页标题 27，大数字 28。
  static const double fontCaption = 11;
  static const double fontLabel = 12;
  static const double fontBodySm = 13;
  static const double fontBody = 14;
  static const double fontBodyLg = 15;
  static const double fontButton = 15;
  static const double fontSectionTitle = 16;
  static const double fontPageTitle = 20;
  static const double fontDisplay = 27;
  static const double fontBigNumber = 28;
  static const double fontShare3x4 = 24;
  static const double fontShare1x1 = 22;

  /// 圆角 token（V1.1 晨雾流光）：小元素 14、内层 20、卡片 26、弹层 30、胶囊 999。
  static const double radiusSmall = 14;
  static const double radiusButton = 20;
  static const double radiusCard = 26;
  static const double radiusSheet = 30;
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
          color: current.dark ? surface.withValues(alpha: 0.72) : cardFill,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.symmetric(horizontal: gutter, vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusCard),
            side: BorderSide(color: cardBorder, width: 1),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: inputFill,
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
          backgroundColor: sheetBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusCard),
          ),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: sheetBg,
          modalBackgroundColor: sheetBg,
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
