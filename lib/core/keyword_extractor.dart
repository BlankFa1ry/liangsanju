/// 轻量离线中文关键词提取（2~4 字 n-gram + 停用词过滤，用于关键词云）。
/// 不引入重型分词模型，适合本地日记场景。
class KeywordExtractor {
  KeywordExtractor._();

  static const Set<String> stopChars = {
    '的', '了', '是', '在', '我', '有', '和', '就', '不', '人', '都', '一',
    '一个', '上', '也', '很', '到', '说', '要', '去', '你', '会', '着', '没有',
    '看', '好', '自己', '这', '那', '还', '今天', '觉', '得', '但', '但是',
    '可以', '因为', '所以', '然后', '还是', '已经', '真的', '有点', '一些',
    '什么', '怎么', '时候', '现在', '我们', '他们', '她', '他', '它', '呢',
    '吧', '啊', '呀', '哦', '嗯', '把', '被', '给', '让', '从', '跟', '对',
    '与', '及', '或', '而', '又', '再', '只', '才', '更', '最', '太', '挺',
    '这些', '那些', '这样', '那样', '比如', '如果', '虽然', '不过', '其实',
  };

  /// 仅纯虚词/助词用于 n-gram 首尾边界过滤，避免误杀「开会」「休息」等实义词。
  static const Set<String> edgeStopChars = {
    '的', '了', '是', '在', '和', '就', '不', '都', '也', '很', '而', '但',
    '把', '被', '给', '让', '呢', '吧', '啊', '呀', '哦', '嗯', '又', '再',
    '才', '只', '更', '最', '太', '挺', '与', '及', '或', '则', '却', '竟',
    '还', '从', '对', '跟', '向', '往', '以', '为', '于', '之', '其',
    '我', '你', '他', '她', '它', '们', '个', '些', '么', '什', '怎', '吗',
  };

  static final RegExp _han = RegExp(r'[\u4e00-\u9fff]+');

  static Map<String, int> extract(List<String> contents, {int topN = 30}) {
    final counts = <String, int>{};
    for (final text in contents) {
      for (final match in _han.allMatches(text)) {
        final run = match.group(0) ?? '';
        for (var n = 2; n <= 4; n++) {
          for (var i = 0; i + n <= run.length; i++) {
            final gram = run.substring(i, i + n);
            if (stopChars.contains(gram)) continue;
            if (gram.startsWith('的') || gram.endsWith('的')) continue;
            if (gram.startsWith('了') || gram.endsWith('了')) continue;
            // 去掉首尾单字停用词，保留中间有意义的组合
            if (edgeStopChars.contains(gram.substring(0, 1)) ||
                edgeStopChars.contains(gram.substring(n - 1))) {
              continue;
            }
            counts[gram] = (counts[gram] ?? 0) + 1;
          }
        }
      }
    }
    // 过滤只出现一次的长碎片，优先保留高频短词
    final candidates = counts.entries
        .where((e) => e.value >= 2)
        .toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.length.compareTo(b.key.length);
      });
    final result = <String, int>{};
    for (final e in candidates) {
      // 去掉已被更长高频词完全包含且频次相同的短片段
      final covered = result.keys.any(
        (k) => k.length > e.key.length && k.contains(e.key) && result[k]! >= e.value,
      );
      if (covered) continue;
      result[e.key] = e.value;
      if (result.length >= topN) break;
    }
    return result;
  }
}
