import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/question_model.dart';
import '../../../../data/services/puzzle_oasis_service.dart';
import '../../../widgets/puzzles/puzzle_stage_dispatcher.dart';

/// Renders the active battle progress bar, historical question card, polymorphic
/// interactive puzzle OR 4-option MCQ tiles, and the 1-line Quick Correction Card.
class ConquestBattleQuestionCard extends StatelessWidget {
  final Question question;
  final int currentIndex;
  final int totalQuestions;
  final int? selectedOptionIndex;
  final bool isAnswered;
  final String? activeQuickCorrection;
  final ValueChanged<int> onSelectOption;
  final PuzzleCompletedCallback? onPuzzleCompleted;
  final VoidCallback onNextQuestion;

  const ConquestBattleQuestionCard({
    super.key,
    required this.question,
    required this.currentIndex,
    required this.totalQuestions,
    required this.selectedOptionIndex,
    required this.isAnswered,
    required this.activeQuickCorrection,
    required this.onSelectOption,
    this.onPuzzleCompleted,
    required this.onNextQuestion,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final progress = (currentIndex + 1) / (totalQuestions <= 0 ? 1 : totalQuestions);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(
                customTheme.sovereignAccent,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (PuzzleStageDispatcher.canRenderInteractive(question))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: customTheme.sovereignAccent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: customTheme.sovereignAccent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    '✨ نمط تفاعلي: ${question.questionType.arabicLabel}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: customTheme.sovereignAccent,
                    ),
                  ),
                ),
              ),
            ),
          if (question.questionType != QuestionType.trueFalseSwipe ||
              !PuzzleStageDispatcher.canRenderInteractive(question)) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: customTheme.surfaceCard.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: customTheme.sovereignAccent.withValues(alpha: 0.55),
                ),
              ),
              child: Text(
                question.questionText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  height: 1.5,
                  color: Color(0xFFFFF8E1),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          PuzzleStageDispatcher(
            question: question,
            isLocked: isAnswered,
            onPuzzleCompleted: (outcome) => onPuzzleCompleted?.call(outcome),
            onPurchaseHint: (cost, _) =>
                PuzzleOasisService.instance.purchaseHint(cost: cost),
            mcqFallbackBuilder: (_) => Column(
              children: List.generate(question.options.length, (i) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildOptionTile(i, customTheme),
                );
              }),
            ),
          ),
          if (isAnswered && activeQuickCorrection != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const ValueKey('in_battle_quick_correction_card'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: customTheme.readingSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: customTheme.sovereignAccent.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lightbulb_rounded,
                    color: customTheme.sovereignAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      activeQuickCorrection!,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        height: 1.45,
                        color: customTheme.readingText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                key: const ValueKey('battle_next_question_btn'),
                onPressed: onNextQuestion,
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
                child: Text(
                  currentIndex + 1 < totalQuestions
                      ? 'السؤال التالي ←'
                      : 'عرض نتيجة المعركة',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOptionTile(int index, AppCustomTheme customTheme) {
    final isSelected = selectedOptionIndex == index;
    final isCorrectOption = index == question.correctAnswerIndex;

    Color bg = customTheme.surfaceCard.withValues(alpha: 0.78);
    Color border = customTheme.sovereignAccent.withValues(alpha: 0.35);

    if (isAnswered) {
      if (isCorrectOption) {
        bg = const Color(0xFF14532D);
        border = const Color(0xFF4ADE80);
      } else if (isSelected) {
        bg = const Color(0xFF7F1D1D);
        border = const Color(0xFFF87171);
      }
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        key: ValueKey('battle_option_$index'),
        onPressed: isAnswered ? null : () => onSelectOption(index),
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: const Color(0xFFFFF8E1),
          disabledForegroundColor: const Color(0xFFFFF8E1),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: border, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                question.options[index],
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFFF8E1),
                ),
              ),
            ),
            if (isAnswered && isCorrectOption)
              const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80))
            else if (isAnswered && isSelected)
              const Icon(Icons.cancel_rounded, color: Color(0xFFF87171)),
          ],
        ),
      ),
    );
  }
}

/// شاشة الحالة الفارغة أو خطأ تحميل أسئلة مرحلة الغزوة
class ConquestBattleEmptyState extends StatelessWidget {
  final bool loadFailed;
  final VoidCallback onAction;

  const ConquestBattleEmptyState({
    super.key,
    required this.loadFailed,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              loadFailed ? Icons.cloud_off_rounded : Icons.hourglass_top_rounded,
              color: customTheme.sovereignAccent,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              loadFailed
                  ? 'تعذر تحميل أسئلة هذه المرحلة — يرجى إعادة المحاولة'
                  : 'قريباً ⏳ — حزمة أسئلة هذا الفصل تُجهّز للنشر عبر السحابة',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFFFFF8E1),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                key: const ValueKey('battle_empty_action_btn'),
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: customTheme.sovereignAccent,
                  foregroundColor: customTheme.onAccent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                ),
                child: Text(
                  loadFailed ? 'إعادة المحاولة' : 'العودة للخريطة',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
