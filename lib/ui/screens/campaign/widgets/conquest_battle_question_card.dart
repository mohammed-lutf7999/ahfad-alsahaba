import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/question_model.dart';

/// Renders the active battle progress bar, historical question card, 4 answer
/// tiles, and the 1-line Quick Correction Card with «السؤال التالي ←» CTA.
class ConquestBattleQuestionCard extends StatelessWidget {
  final Question question;
  final int currentIndex;
  final int totalQuestions;
  final int? selectedOptionIndex;
  final bool isAnswered;
  final String? activeQuickCorrection;
  final ValueChanged<int> onSelectOption;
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
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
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
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.55,
                color: Color(0xFFFFF8E1),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(question.options.length, (i) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildOptionTile(i, customTheme),
            );
          }),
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
