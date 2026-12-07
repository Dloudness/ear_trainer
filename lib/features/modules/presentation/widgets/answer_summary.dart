import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// On top of the answer screen: a green check or a red cross.
class ResultIcon extends StatelessWidget {
  const ResultIcon({super.key, required this.isCorrect});

  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final color = isCorrect ? AppColors.right : AppColors.wrong;
    return Center(
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.14),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Icon(
          isCorrect ? Icons.check_rounded : Icons.close_rounded,
          size: 34,
          color: color,
        ),
      ),
    );
  }
}

/// On the answer screen: what the listener chose (green if right, red with a
/// cross if wrong) and, when it was wrong, what it was, in green.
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
        child: Column(
          children: [
            _Line(right: isCorrect, caption: 'Elegiste', text: chosen),
            if (answer != null) ...[
              const SizedBox(height: 8),
              _Line(right: true, caption: 'Era', text: answer),
            ],
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.right, required this.caption, required this.text});

  final bool right;
  final String caption;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = right ? AppColors.right : AppColors.wrong;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            right ? Icons.check_rounded : Icons.close_rounded,
            size: 22,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$caption: '),
                  TextSpan(
                    text: text,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              style: AppTypography.caption.copyWith(
                fontSize: 15.5,
                height: 1.4,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What an answer opened (a level, a practice), kept on the answer screen
/// after its floating notice leaves.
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
              Icons.lock_open_rounded,
              size: 16,
              color: AppColors.cyan,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: AppTypography.caption.copyWith(
                fontSize: 13.5,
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
