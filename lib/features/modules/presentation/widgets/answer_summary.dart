import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// On the answer screen: what the listener chose and, when it was wrong,
/// what it was.
class AnswerSummary extends StatelessWidget {
  const AnswerSummary({
    super.key,
    required this.chosen,
    required this.isCorrect,
    this.answer,
  });

  final String chosen;
  final bool isCorrect;

  /// The right answer, shown only after a wrong one (null: not shown).
  final String? answer;

  @override
  Widget build(BuildContext context) {
    final answer = isCorrect ? null : this.answer;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Colors.white.withValues(alpha: 0.04),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              _Line(
                icon: isCorrect ? Icons.check_rounded : Icons.close_rounded,
                color: isCorrect ? AppColors.cyan : AppColors.orange,
                caption: 'Elegiste',
                text: chosen,
              ),
              if (answer != null) ...[
                const SizedBox(height: 10),
                _Line(
                  icon: Icons.check_rounded,
                  color: AppColors.cyan,
                  caption: 'Era',
                  text: answer,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.color,
    required this.caption,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String caption;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$caption: ',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                TextSpan(
                  text: text,
                  style: TextStyle(color: AppColors.textPrimary),
                ),
              ],
            ),
            style: AppTypography.caption.copyWith(fontSize: 14, height: 1.35),
          ),
        ),
      ],
    );
  }
}

/// One discreet line about the listener's progress (streak, how close the
/// next level is). Only on the answer screen, never while listening.
class ProgressNote extends StatelessWidget {
  const ProgressNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.trending_up_rounded,
              size: 16,
              color: AppColors.cyan,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: AppTypography.caption.copyWith(
                fontSize: 13,
                height: 1.35,
                color: AppColors.cyan,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
