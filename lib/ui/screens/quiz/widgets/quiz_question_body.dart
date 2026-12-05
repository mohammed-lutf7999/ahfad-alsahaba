import 'package:flutter/material.dart';
import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/question_model.dart';
import '../../../../data/services/puzzle_oasis_service.dart';
import '../../../widgets/option_button.dart';
import '../../../widgets/puzzles/puzzle_stage_dispatcher.dart';
import '../../../widgets/question_card.dart';

class QuizQuestionBody extends StatelessWidget {
  final Question question;
  final int questionNumber;
  final int totalQuestions;
  final bool isAnswered;
  final int? selectedAnswerIndex;
  final List<int> hiddenOptionIndices;
  final Animation<double> fadeAnimation;
  final Animation<Offset> slideAnimation;
  final ValueChanged<int> onSelectOption;
  final PuzzleCompletedCallback? onPuzzleCompleted;

  const QuizQuestionBody({
    super.key,
    required this.question,
    required this.questionNumber,
    required this.totalQuestions,
    required this.isAnswered,
    required this.selectedAnswerIndex,
    required this.hiddenOptionIndices,
    required this.fadeAnimation,
    required this.slideAnimation,
    required this.onSelectOption,
    this.onPuzzleCompleted,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      physics: const BouncingScrollPhysics(),
      child: FadeTransition(
        opacity: fadeAnimation,
        child: SlideTransition(
          position: slideAnimation,
          child: Column(
            children: [
              QuestionCard(
                questionText: question.questionText,
                questionNumber: questionNumber,
                totalQuestions: totalQuestions,
              ),
              const SizedBox(height: 8),
              if (isAnswered && question.explanation != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: customTheme.surfaceCard.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: customTheme.borderAccent,
                    ),
                  ),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Icon(
                        Icons.lightbulb_rounded,
                        color: customTheme.sovereignAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          question.explanation!,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontSize: 13,
                            color: customTheme.readingText,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (!(isAnswered && question.explanation != null))
                const SizedBox(height: 8),
              PuzzleStageDispatcher(
                question: question,
                isLocked: isAnswered,
                onPuzzleCompleted: (o) => onPuzzleCompleted?.call(o),
                onPurchaseHint: (cost, _) =>
                    PuzzleOasisService.instance.purchaseHint(cost: cost),
                mcqFallbackBuilder: (_) => Column(
                  children: List.generate(question.options.length, (index) {
                    if (hiddenOptionIndices.contains(index)) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: OptionButton(
                        text: question.options[index],
                        index: index,
                        isSelected: selectedAnswerIndex == index,
                        isCorrect: index == question.correctAnswerIndex,
                        isAnswered: isAnswered,
                        onTap: () => onSelectOption(index),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
