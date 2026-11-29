import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/question_model.dart';

/// Compact historical insight bottom sheet shown by the Wise Teacher mode
/// when a player misses a question that includes an explanation.
class HistoricalInsightSheet extends StatelessWidget {
  final Question question;
  final String? selectedAnswerText;

  const HistoricalInsightSheet({
    super.key,
    required this.question,
    this.selectedAnswerText,
  });

  static Future<void> show(
    BuildContext context, {
    required Question question,
    String? selectedAnswerText,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) => HistoricalInsightSheet(
        question: question,
        selectedAnswerText: selectedAnswerText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final correctText =
        question.correctAnswerIndex >= 0 &&
            question.correctAnswerIndex < question.options.length
        ? question.options[question.correctAnswerIndex]
        : '';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: customTheme.surfaceCard.withValues(alpha: 1.0),
        surfaceTintColor: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            color: customTheme.surfaceCard.withValues(alpha: 1.0),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: customTheme.borderAccent,
              width: 1.4,
            ),
          ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: customTheme.sovereignAccent
                            .withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: customTheme.sovereignAccent
                              .withValues(alpha: 0.6),
                        ),
                      ),
                      child: Icon(
                        Icons.auto_stories_rounded,
                        color: customTheme.sovereignAccent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إضاءة المعلم الحكيم',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: customTheme.sovereignAccent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'سيُجدول هذا السؤال للمراجعة بعد 24 ساعة',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: customTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (correctText.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.successColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.successColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppTheme.successColor,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'الإجابة الصحيحة: $correctText',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: customTheme.textLight,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: customTheme.readingSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: customTheme.borderSubtle),
                  ),
                  child: Text(
                    (question.explanation ?? '').trim(),
                    style: TextStyle(
                      fontSize: 13.5,
                      color: customTheme.readingText,
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: customTheme.sovereignAccent,
                      foregroundColor: customTheme.onAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'فهمت، متابعة',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}
