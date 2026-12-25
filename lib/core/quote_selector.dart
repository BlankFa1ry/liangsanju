import 'dart:math';

/// 心语句子选择与从日记抽句纯逻辑（V3.4）。
/// - 抽句：把长日记拆成适合心语卡/桌面组件的短句，用户可再编辑；
/// - 轮换：用户自有心语按约 1/3 概率进入「今日心语」与「换一句」，
///   形成「翻到以前写给自己的话」的小惊喜，同时不淹没 3829 条内置心语。
class QuoteSelector {
  QuoteSelector._();

  static const int minLength = 4;
  static const int maxLength = 40;
  static const int personalEveryNDays = 3;

  /// 从日记正文提取候选心语：按中英文句末标点与换行切分，保留原句顺序并去重。
  static List<String> extractCandidates(
    String content, {
    int minLen = minLength,
    int maxLen = maxLength,
  }) {
    final text = content.trim();
    if (text.isEmpty) return const [];
    final parts = text.split(RegExp(r'[。！？!?\n；;]+'));
    final seen = <String>{};
    final result = <String>[];
    for (final raw in parts) {
      final s = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (s.length < minLen || s.length > maxLen) continue;
      if (seen.add(s)) result.add(s);
    }
    if (result.isEmpty && text.length >= minLen) {
      result.add(text.substring(0, min(text.length, maxLen)));
    }
    return result;
  }

  /// 每日确定性选句：固定句优先； otherwise 每 3 天有一次从用户心语抽一句。
  static String daily({
    required int dayIndex,
    required List<String> basePool,
    List<String> personalQuotes = const [],
    String? pinnedQuote,
  }) {
    if (pinnedQuote != null && pinnedQuote.trim().isNotEmpty) {
      return pinnedQuote.trim();
    }
    if (basePool.isEmpty && personalQuotes.isEmpty) return '今天也请温柔地对待自己。';
    final personal = personalQuotes
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (personal.isNotEmpty &&
        dayIndex.abs() % personalEveryNDays == 0) {
      final random = Random(dayIndex.abs() * 2654435761 + 3819);
      return personal[random.nextInt(personal.length)];
    }
    if (basePool.isEmpty) return personal[dayIndex.abs() % personal.length];
    return basePool[dayIndex.abs() % basePool.length];
  }

  /// 手动「换一句」：排除当前句；有自有心语时约 1/3 概率抽到自己的话。
  static String next({
    required List<String> basePool,
    List<String> personalQuotes = const [],
    String? current,
    Random? random,
  }) {
    final rng = random ?? Random();
    final personal = personalQuotes
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e != current)
        .toList();
    final base = basePool.where((e) => e != current).toList();
    if (personal.isEmpty && base.isEmpty) return current ?? '今天也请温柔地对待自己。';
    if (personal.isNotEmpty && base.isEmpty) {
      return personal[rng.nextInt(personal.length)];
    }
    if (personal.isNotEmpty && rng.nextInt(personalEveryNDays) == 0) {
      return personal[rng.nextInt(personal.length)];
    }
    return base[rng.nextInt(base.length)];
  }
}
