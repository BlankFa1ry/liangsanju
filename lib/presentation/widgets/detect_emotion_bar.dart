import 'package:material_ui/material_ui.dart';

import '../../core/emotion_model.dart';
import '../../core/emotion_scale.dart';
import '../../core/local_emotion.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import 'emotion_picker.dart' show EmotionPicker;

/// 一次「按正文识别」的结果，交给编辑页一次性写回所有情绪状态。
class EmotionDetection {
  final String? macroKey;
  final Set<String> emotions;
  final int valence;
  final int arousal;
  final int moodScore;

  const EmotionDetection({
    required this.macroKey,
    required this.emotions,
    required this.valence,
    required this.arousal,
    required this.moodScore,
  });
}

/// V3.3.2：日记正文框下方的第一个操作。
/// 用户只管写，点这一条即由本地情绪引擎推断大方向、细项词、二维坐标和整体心情，
/// 不需要任何手动评分或额外的追问。
class DetectEmotionBar extends StatefulWidget {
  final TextEditingController contentCtrl;
  final int moodScore;
  final ValueChanged<EmotionDetection> onDetected;

  const DetectEmotionBar({
    super.key,
    required this.contentCtrl,
    required this.moodScore,
    required this.onDetected,
  });

  @override
  State<DetectEmotionBar> createState() => _DetectEmotionBarState();
}

class _DetectEmotionBarState extends State<DetectEmotionBar> {
  bool _pressed = false;

  void _detect() {
    final text = widget.contentCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('先写几句，再让两三句帮你识别吧')),
      );
      return;
    }
    final result = LocalEmotion.assess(
      text,
      moodScore: widget.moodScore,
      seed: 'draft|$text',
    );
    final valence = result.analysis.valence ?? 50;
    final arousal = result.analysis.arousal ?? 45;
    widget.onDetected(
      EmotionDetection(
        macroKey: result.macroKey,
        emotions: result.suggestedEmotions.toSet(),
        valence: valence,
        arousal: arousal,
        // 与 _syncMoodFromEmotion 的口径一致：整体心情完全由引擎判断。
        moodScore: EmotionScale.moodFromValence(valence),
      ),
    );
    final cueText = result.cues.take(3).join('、');
    final names = result.suggestedEmotions
        .map(EmotionCatalog.labelOf)
        .take(3)
        .join('、');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '识别到${names.isEmpty ? '此刻的状态' : '「$names」'} · '
          '${EmotionPicker.describe(valence, arousal)}'
          '${cueText.isEmpty ? '' : '（线索：$cueText）'}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final duration = XgMotion.duration(context, XgMotion.fast);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: _detect,
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: duration,
        curve: XgMotion.standard,
        child: AnimatedContainer(
          duration: duration,
          curve: XgMotion.standard,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                XgTheme.primary.withValues(alpha: _pressed ? 0.24 : 0.14),
                XgTheme.primarySoft.withValues(alpha: 0.9),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(XgTheme.radiusCard),
            border: Border.all(
              color: XgTheme.primary.withValues(alpha: _pressed ? 0.55 : 0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: XgTheme.surface,
                  borderRadius: BorderRadius.circular(XgTheme.radiusSmall),
                ),
                child: Icon(Icons.auto_awesome_outlined,
                    size: 19, color: XgTheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '按正文识别',
                      style: TextStyle(
                          fontSize: XgTheme.fontBody,
                          fontWeight: FontWeight.w600,
                          color: XgTheme.textMain),
                    ),
                    SizedBox(height: 3),
                    Text(
                      '边写边自动识别，也可点这里重新判断',
                      style: TextStyle(fontSize: XgTheme.fontLabel, color: XgTheme.textSub),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_ios,
                  size: 14, color: XgTheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
