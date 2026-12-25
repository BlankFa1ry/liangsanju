import 'package:material_ui/material_ui.dart';

/// 心光视觉主题：低刺激、温暖、克制的情绪陪伴风格。
class XgTheme {
  static const Color background = Color(0xFFFAF7F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color primary = Color(0xFF5B9A8B);
  static const Color primarySoft = Color(0xFFE6F1ED);
  static const Color textMain = Color(0xFF2F3A38);
  static const Color textSub = Color(0xFF5C6B66);
  static const Color divider = Color(0xFFEDE8E0);
  static const Color danger = Color(0xFFC96A5B);
  static const Color warning = Color(0xFFD99A4E);

  /// 1~5 级情绪对应色阶：低落 -> 明亮。
  static const List<Color> moodColors = [
    Color(0xFF7A8FA6), // 1 低落
    Color(0xFF9B8FA6), // 2 疲惫
    Color(0xFF5B9A8B), // 3 平静
    Color(0xFFE0A458), // 4 愉悦
    Color(0xFFE07A5F), // 5 明亮
  ];

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          surface: background,
          primary: primary,
        ),
        scaffoldBackgroundColor: background,
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: textMain,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: textMain,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: divider, width: 1),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 2,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: divider),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: primary, width: 1.5),
          ),
          hintStyle: const TextStyle(color: textSub, fontSize: 14),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      );

  static Color moodColor(int score) {
    final i = score.clamp(1, 5) - 1;
    return moodColors[i];
  }
}
