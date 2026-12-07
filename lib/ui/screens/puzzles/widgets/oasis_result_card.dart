import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/puzzle_oasis_models.dart';
import '../../../widgets/royal_coin_icon.dart';

/// Celebratory stage completion summary for «واحة الألغاز والكلمات».
class OasisResultCard extends StatelessWidget {
  final OasisStageOutcome outcome;
  final VoidCallback onRetry;
  final VoidCallback onDone;

  const OasisResultCard({
    super.key,
    required this.outcome,
    required this.onRetry,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final passed = outcome.starsEarned >= 1;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: theme.surfaceCard.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: theme.sovereignAccent.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  return Icon(
                    i < outcome.starsEarned
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 40,
                    color: i < outcome.starsEarned
                        ? const Color(0xFFFFD700)
                        : theme.textMuted.withValues(alpha: 0.35),
                  );
                }),
              ),
              const SizedBox(height: 10),
              Text(
                passed ? 'أحسنت يا فارس الكلمة! ✨' : 'حاول مجدداً للنجاح ⚔️',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: theme.textLight,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'الإجابات الصحيحة: ${outcome.correctCount} / ${outcome.totalQuestions}',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5,
                  color: theme.textMuted,
                ),
              ),
              if (outcome.dinarsAwarded > 0) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: theme.sovereignAccent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RoyalCoinIcon(size: 18),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '+${outcome.dinarsAwarded} دينار${outcome.isDailyBonusAwarded ? ' (شامل مكافأة اليوم!)' : ''}',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: theme.sovereignAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        key: const ValueKey('oasis_retry_btn'),
                        onPressed: onRetry,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.textLight,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          side: BorderSide(
                            color: theme.sovereignAccent.withValues(alpha: 0.5),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'إعادة اللعب',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        key: const ValueKey('oasis_done_btn'),
                        onPressed: onDone,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.sovereignAccent,
                          foregroundColor: theme.onAccent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'العودة للواحة',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
