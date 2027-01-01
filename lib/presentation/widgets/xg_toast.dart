import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';

OverlayEntry? _activeToast;

/// V1.1.1 统一轻提示：不再用系统黑底 SnackBar / Toast。
/// 采用和全站一致的玻璃胶囊，从顶部轻轻滑入，停 2.4 秒自动收起；
/// 不占底部操作区，不会挡住底栏、弹层按钮或「记下此刻」。
void showXgToast(BuildContext context, String message, {bool error = false}) {
  if (message.trim().isEmpty) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final previous = _activeToast;
  if (previous != null && previous.mounted) previous.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _XgToastHost(
      message: message,
      error: error,
      onDone: () {
        if (_activeToast == entry) {
          if (entry.mounted) entry.remove();
          _activeToast = null;
        }
      },
    ),
  );
  _activeToast = entry;
  overlay.insert(entry);
}

class _XgToastHost extends StatefulWidget {
  final String message;
  final bool error;
  final VoidCallback onDone;

  const _XgToastHost({
    required this.message,
    required this.error,
    required this.onDone,
  });

  @override
  State<_XgToastHost> createState() => _XgToastHostState();
}

class _XgToastHostState extends State<_XgToastHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  Timer? _hold;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _hold = Timer(const Duration(milliseconds: 2400), _dismiss);
  }

  Future<void> _dismiss() async {
    if (!mounted || _closing) return;
    _closing = true;
    _hold?.cancel();
    await _c.reverse();
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _hold?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = XgMotion.reduced(context);
    final accent = widget.error ? XgTheme.danger : XgTheme.primary;
    final bg = widget.error
        ? Color.lerp(XgTheme.sheetBg, XgTheme.danger, 0.06)!
        : XgTheme.sheetBg;
    final slide = reduced
        ? const AlwaysStoppedAnimation<Offset>(Offset.zero)
        : Tween<Offset>(
            begin: const Offset(0, -0.35),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: _c, curve: XgMotion.standard));
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 10,
      left: 0,
      right: 0,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: FadeTransition(
              opacity: reduced ? kAlwaysCompleteAnimation : _c,
              child: SlideTransition(
                position: slide,
                child: Semantics(
                  liveRegion: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _dismiss,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius:
                              BorderRadius.circular(XgTheme.radiusButton),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.22),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: XgTheme.cardShadow,
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                widget.error
                                    ? Icons.error_outline_rounded
                                    : Icons.check_rounded,
                                size: 17,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                widget.message,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: XgTheme.fontBodySm,
                                  fontWeight: FontWeight.w600,
                                  height: 1.4,
                                  color: XgTheme.textMain,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
