import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../models/practice_path.dart';

/// The floating notice between answering and the result: a right answer, a
/// streak, a level about to open or just opened. It shows over the exercise
/// and leaves on its own (or with a tap), then [onDone] goes to the result.
class FloatingNotice extends StatefulWidget {
  const FloatingNotice({super.key, required this.notice, required this.onDone});

  final ProgressNotice notice;
  final VoidCallback onDone;

  /// How long it stays: just long enough to read it.
  static Duration holdFor(ProgressNotice notice) => switch (notice.kind) {
    NoticeKind.unlocked => const Duration(milliseconds: 2600),
    _ when notice.message != null => const Duration(milliseconds: 2000),
    _ => const Duration(milliseconds: 800),
  };

  @override
  State<FloatingNotice> createState() => _FloatingNoticeState();
}

class _FloatingNoticeState extends State<FloatingNotice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 180),
  );
  Timer? _timer;
  var _leaving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_motion.forward());
    _timer = Timer(FloatingNotice.holdFor(widget.notice), _leave);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _motion.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    _timer?.cancel();
    await _motion.reverse().orCancel.catchError((Object _) {});
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final notice = widget.notice;
    final (icon, color) = switch (notice.kind) {
      NoticeKind.right => (Icons.check_rounded, AppColors.right),
      NoticeKind.streak => (
        Icons.local_fire_department_rounded,
        AppColors.orange,
      ),
      NoticeKind.close => (Icons.trending_up_rounded, AppColors.cyan),
      NoticeKind.unlocked => (Icons.lock_open_rounded, AppColors.cyan),
    };
    final still = MediaQuery.of(context).disableAnimations;
    final message = notice.message;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(_leave()),
      child: FadeTransition(
        opacity: CurvedAnimation(parent: _motion, curve: Curves.easeOut),
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.6),
          child: Center(
            child: ScaleTransition(
              scale: still
                  ? const AlwaysStoppedAnimation(1)
                  : Tween<double>(begin: 0.8, end: 1).animate(
                      CurvedAnimation(
                        parent: _motion,
                        curve: Curves.easeOutBack,
                        reverseCurve: Curves.easeIn,
                      ),
                    ),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 28),
                  padding: const EdgeInsets.fromLTRB(28, 26, 28, 26),
                  constraints: const BoxConstraints(
                    maxWidth: 380,
                    minWidth: 240,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: const Color(0xFF10141C),
                    border: Border.all(
                      color: color.withValues(alpha: 0.7),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 44,
                        spreadRadius: -6,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withValues(alpha: 0.16),
                        ),
                        child: Icon(icon, size: 36, color: color),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        notice.title,
                        textAlign: TextAlign.center,
                        style: AppTypography.cardTitle.copyWith(
                          fontSize: 23,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (message != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: AppTypography.caption.copyWith(
                            fontSize: 15,
                            height: 1.4,
                            color: const Color(0xFFCBD5E1),
                          ),
                        ),
                      ],
                    ],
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
