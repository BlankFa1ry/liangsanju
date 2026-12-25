import 'emotion_scale.dart';

/// 情绪急救与即时调节模型（V3.2，V3.8 统一刻度）。
///
/// 理论依据：
/// - Gross(1998) 情绪调节过程模型：本模块聚焦「反应调节」（呼吸、感官锚定）
///   与「注意分配」（把注意力从反刍念头拉回身体与环境），不涉及认知重评的说教；
/// - Russell(1980) Circumplex：按效价 × 唤醒象限推荐不同节律，高唤醒先降唤醒，
///   低落低能量先做温和的感官锚定，避免强行「振作起来」；
/// - 4-7-8 呼吸（Andrew Weil，源于 Pranayama 调息）与延长呼气激活副交感；
/// - 5-4-3-2-1 感官着陆是 CBT / DBT 常用的正念接地技术，用于打断急性焦虑与反刍。
///
/// 全部为本地确定性计算，无联网、无采集、无诊断承诺。
class BreathPhase {
  final String key;
  final String label;
  final int seconds;

  const BreathPhase(this.key, this.label, this.seconds);
}

class BreathingPattern {
  final String key;
  final String title;
  final String subtitle;
  final String psychology;
  final List<BreathPhase> phases;
  final int rounds;

  const BreathingPattern({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.psychology,
    required this.phases,
    required this.rounds,
  });

  int get cycleSeconds =>
      phases.fold<int>(0, (sum, p) => sum + p.seconds);
  int get totalSeconds => cycleSeconds * rounds;
}

class RegulationExercise {
  final String key;
  final String title;
  final String subtitle;
  final String tag;
  final String psychology;
  final String stepHint;
  final BreathingPattern? breathing;
  final List<String> checklist;

  const RegulationExercise({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.psychology,
    required this.stepHint,
    this.breathing,
    this.checklist = const [],
  });

  bool get isTimed => breathing != null;
}

class RegulationCatalog {
  RegulationCatalog._();

  static const breathing478 = BreathingPattern(
    key: '478',
    title: '4-7-8 放松呼吸',
    subtitle: '吸气 4 秒 · 屏息 7 秒 · 呼气 8 秒',
    psychology: '延长呼气比例可激活副交感神经，帮助高唤醒状态回落（Gross 反应调节）',
    rounds: 3,
    phases: [
      BreathPhase('inhale', '慢慢吸气', 4),
      BreathPhase('hold', '轻轻屏息', 7),
      BreathPhase('exhale', '缓缓呼气', 8),
    ],
  );

  static const breathingBox = BreathingPattern(
    key: 'box',
    title: '箱式呼吸',
    subtitle: '吸 4 · 停 4 · 呼 4 · 停 4',
    psychology: '等长节律为注意力提供稳定锚点，适合思绪打转时把节奏找回来（注意分配）',
    rounds: 4,
    phases: [
      BreathPhase('inhale', '吸气', 4),
      BreathPhase('hold', '停一停', 4),
      BreathPhase('exhale', '呼气', 4),
      BreathPhase('hold', '再停一停', 4),
    ],
  );

  static const grounding54321 = RegulationExercise(
    key: 'grounding54321',
    title: '5-4-3-2-1 感官着陆',
    subtitle: '把注意力轻轻带回此刻的房间',
    tag: '约 2 分钟',
    psychology: 'CBT / DBT 接地技术：用五感取代反刍念头，降低急性焦虑与麻木感',
    stepHint: '不必找得特别准确，注意到就好',
    checklist: [
      '看见 5 样东西：窗框、杯子、书脊…',
      '摸到 4 种触感：衣料、桌面、杯壁…',
      '听到 3 种声音：空调、远处车声、呼吸…',
      '闻到 2 种气味：空气、茶、洗衣液…',
      '尝到 1 种味道：喝水后留下的味道也可以',
    ],
  );

  static const List<RegulationExercise> exercises = [
    RegulationExercise(
      key: 'breathing478',
      title: '4-7-8 放松呼吸',
      subtitle: '把绷紧的呼吸慢慢放长',
      tag: '约 1 分钟',
      psychology: '延长呼气激活副交感神经，帮助身体从高唤醒回到平稳（Gross 反应调节）',
      stepHint: '呼气时不必用力，像轻轻吹凉一杯热茶',
      breathing: breathing478,
    ),
    RegulationExercise(
      key: 'breathingBox',
      title: '箱式呼吸',
      subtitle: '给打转的念头一个稳定的节拍',
      tag: '约 1 分钟',
      psychology: '等长四拍为注意力提供锚点，适合焦虑与思绪纷乱（注意分配）',
      stepHint: '数拍即可，屏息不舒服就自然缩短',
      breathing: breathingBox,
    ),
    grounding54321,
  ];

  static RegulationExercise? byKey(String key) {
    for (final e in exercises) {
      if (e.key == key) return e;
    }
    return null;
  }

  /// 按 Russell 二维坐标给出最合适的第一项练习与理由。
  /// 高唤醒优先降唤醒；低唤醒负效价优先温和感官锚定，不做「快振作」式催促。
  static ({String key, String reason}) recommend({
    required int valence,
    required int arousal,
  }) {
    if (valence < EmotionScale.valenceCenter && arousal >= EmotionScale.highArousal) {
      return (
        key: 'breathing478',
        reason: '此刻偏紧绷，先让呼气把身体从高唤醒里带下来，再处理事情。',
      );
    }
    if (valence < EmotionScale.valenceCenter) {
      return (
        key: 'grounding54321',
        reason: '能量偏低时不必强求振作，先用五感轻轻回到当下就够了。',
      );
    }
    if (arousal >= EmotionScale.highArousal) {
      return (
        key: 'breathingBox',
        reason: '心里亮但节奏偏快，用等长呼吸把这份劲稳稳托住。',
      );
    }
    return (
      key: 'breathing478',
      reason: '现在比较安稳，做一轮舒缓呼吸，把这份平静多留一会儿。',
    );
  }
}

/// 呼吸引导在任意秒数下的确定性状态，便于 UI 渲染与单元测试。
class BreathState {
  final int round; // 从 1 开始
  final int totalRounds;
  final BreathPhase phase;
  final int phaseIndex;
  final int remainingSeconds;
  final double phaseProgress; // 0~1
  final bool finished;

  const BreathState({
    required this.round,
    required this.totalRounds,
    required this.phase,
    required this.phaseIndex,
    required this.remainingSeconds,
    required this.phaseProgress,
    required this.finished,
  });
}

class BreathTimeline {
  BreathTimeline._();

  static BreathState at(BreathingPattern pattern, int elapsedSeconds) {
    final t = elapsedSeconds < 0 ? 0 : elapsedSeconds;
    final cycle = pattern.cycleSeconds;
    if (t >= pattern.totalSeconds) {
      final last = pattern.phases.last;
      return BreathState(
        round: pattern.rounds,
        totalRounds: pattern.rounds,
        phase: last,
        phaseIndex: pattern.phases.length - 1,
        remainingSeconds: 0,
        phaseProgress: 1,
        finished: true,
      );
    }
    final round = t ~/ cycle + 1;
    var inCycle = t % cycle;
    for (var i = 0; i < pattern.phases.length; i++) {
      final phase = pattern.phases[i];
      if (inCycle < phase.seconds) {
        return BreathState(
          round: round,
          totalRounds: pattern.rounds,
          phase: phase,
          phaseIndex: i,
          remainingSeconds: phase.seconds - inCycle,
          phaseProgress: inCycle / phase.seconds,
          finished: false,
        );
      }
      inCycle -= phase.seconds;
    }
    final last = pattern.phases.last;
    return BreathState(
      round: round,
      totalRounds: pattern.rounds,
      phase: last,
      phaseIndex: pattern.phases.length - 1,
      remainingSeconds: 0,
      phaseProgress: 1,
      finished: false,
    );
  }
}
