import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/question_model.dart';
import '../../../../data/services/app_control_service.dart';
import '../../chat/widgets/quick_phrases_bar.dart';
import 'game_reactions_ribbon.dart';
import 'game_tactical_powerups_bar.dart';

/// Displays the active question card, power-ups, reaction/quick-phrases ribbon, and 4 options.
class OnlineQuestionBoard extends StatelessWidget {
  const OnlineQuestionBoard({
    super.key,
    required this.question,
    required this.isBot,
    required this.isAnswered,
    required this.selectedAnswer,
    required this.hiddenOptionIndices,
    required this.showQuickPhrases,
    required this.random,
    required this.onInsightUsed,
    required this.onReactionSelected,
    required this.onToggleQuickPhrases,
    required this.onQuickPhraseSelected,
    required this.onOptionSelected,
  });

  final Question question;
  final bool isBot;
  final bool isAnswered;
  final int selectedAnswer;
  final Set<int> hiddenOptionIndices;
  final bool showQuickPhrases;
  final Random random;
  final void Function(Set<int> newHidden) onInsightUsed;
  final void Function(String emoji) onReactionSelected;
  final VoidCallback onToggleQuickPhrases;
  final void Function(String phrase) onQuickPhraseSelected;
  final void Function(int index) onOptionSelected;

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final quickPhrasesEnabled =
        AppControlService.instance.featureFlagsNotifier.value.quickPhrases;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Column(
        children: [
          _buildQuestionCard(question.questionText, customTheme),
          const SizedBox(height: 10),
          GameTacticalPowerUpsBar(
            question: question,
            isAnswered: isAnswered,
            hiddenOptionIndices: hiddenOptionIndices,
            random: random,
            onInsightUsed: onInsightUsed,
          ),
          const SizedBox(height: 8),
          if (!isBot) ...[
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                GameReactionsRibbon(onReactionSelected: onReactionSelected),
                if (quickPhrasesEnabled)
                  InkWell(
                    key: const Key('toggle_quick_phrases_btn'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: onToggleQuickPhrases,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: showQuickPhrases
                            ? accent
                            : customTheme.surfaceCard.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Icon(
                        Icons.chat_rounded,
                        size: 18,
                        color:
                            showQuickPhrases ? customTheme.onAccent : accent,
                      ),
                    ),
                  ),
              ],
            ),
            if (showQuickPhrases && quickPhrasesEnabled) ...[
              const SizedBox(height: 6),
              QuickPhrasesBar(
                compact: true,
                onPhraseSelected: onQuickPhraseSelected,
              ),
            ],
          ],
          const SizedBox(height: 10),
          ...List.generate(question.options.length, (i) {
            if (hiddenOptionIndices.contains(i)) {
              return const SizedBox.shrink();
            }
            return _buildOptionButton(
              i,
              question.options[i],
              question.correctAnswerIndex,
              customTheme,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(String text, AppCustomTheme customTheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: customTheme.surfaceElevated.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: customTheme.borderAccent),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: customTheme.textLight,
          fontSize: 20,
          height: 1.5,
          fontFamily: 'Cairo',
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildOptionButton(
    int index,
    String text,
    int correctIndex,
    AppCustomTheme customTheme,
  ) {
    final accent = customTheme.sovereignAccent;
    final isSelected = selectedAnswer == index;
    final isCorrect = index == correctIndex;

    Color color = customTheme.surfaceCard.withValues(alpha: 0.75);
    Color borderColor = customTheme.borderSubtle;

    if (isAnswered) {
      if (isCorrect) {
        color = const Color(0xFF10B981).withValues(alpha: 0.28);
        borderColor = const Color(0xFF4ADE80);
      } else if (isSelected) {
        color = const Color(0xFFEF4444).withValues(alpha: 0.28);
        borderColor = const Color(0xFFF87171);
      }
    } else if (isSelected) {
      color = accent.withValues(alpha: 0.28);
      borderColor = accent;
    }

    return GestureDetector(
      onTap: isAnswered ? null : () => onOptionSelected(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: borderColor.withValues(alpha: 0.25),
              ),
              child: Center(
                child: Text(
                  String.fromCharCode(65 + index),
                  style: TextStyle(
                    color: isAnswered || isSelected
                        ? borderColor
                        : customTheme.textLight,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: customTheme.textLight, fontSize: 16),
              ),
            ),
            if (isAnswered && isCorrect)
              const Icon(Icons.check_circle, color: Color(0xFF4ADE80)),
            if (isAnswered && isSelected && !isCorrect)
              const Icon(Icons.cancel, color: Color(0xFFF87171)),
          ],
        ),
      ),
    );
  }
}
