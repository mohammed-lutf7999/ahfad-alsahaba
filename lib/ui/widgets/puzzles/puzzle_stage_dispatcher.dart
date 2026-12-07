import 'package:flutter/material.dart';

import '../../../data/models/question_model.dart';
import '../../../data/services/app_control_service.dart';
import 'letter_tiles_rack.dart';
import 'match_pairs_board.dart';
import 'mini_crossword_grid.dart';
import 'puzzle_contracts.dart';
import 'true_false_swipe_card.dart';
import 'verse_sequence_builder.dart';
import 'word_wheel_canvas.dart';

export 'puzzle_contracts.dart';

/// Unified polymorphic dispatcher shared across:
/// 1. Conquest Map Battles (`ConquestBattleScreen` — ALL chapters 1..10)
/// 2. Solo Category Quizzes (`QuizScreen`)
/// 3. Islamic Word Oasis (`PuzzlePlayScreen`)
/// 4. Daily Challenges
///
/// Honors sovereign flag `multi_mode_puzzles` and gracefully falls back to
/// [mcqFallbackBuilder] if disabled remotely or if a payload is invalid.
class PuzzleStageDispatcher extends StatelessWidget {
  final Question question;
  final bool isLocked;
  final PuzzleCompletedCallback onPuzzleCompleted;
  final WidgetBuilder mcqFallbackBuilder;
  final PuzzleHintPurchaser? onPurchaseHint;

  const PuzzleStageDispatcher({
    super.key,
    required this.question,
    required this.isLocked,
    required this.onPuzzleCompleted,
    required this.mcqFallbackBuilder,
    this.onPurchaseHint,
  });

  /// Returns `true` when [question] will render as an interactive puzzle widget
  /// rather than the classic 4-option MCQ tiles.
  static bool canRenderInteractive(Question question) {
    if (!AppControlService.instance.isFeatureEnabled('multi_mode_puzzles')) {
      return false;
    }
    switch (question.questionType) {
      case QuestionType.mcq:
        return false;
      case QuestionType.wordWheel:
        return question.wordWheelPayload != null;
      case QuestionType.miniCrossword:
        return question.miniCrosswordPayload != null;
      case QuestionType.letterTiles:
        return question.letterTilesPayload != null;
      case QuestionType.sequenceOrder:
        return question.sequenceOrderPayload != null;
      case QuestionType.matchPairs:
        return question.matchPairsPayload != null;
      case QuestionType.trueFalseSwipe:
        return question.trueFalseSwipePayload != null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!canRenderInteractive(question)) {
      return mcqFallbackBuilder(context);
    }

    switch (question.questionType) {
      case QuestionType.mcq:
        return mcqFallbackBuilder(context);
      case QuestionType.wordWheel:
        return WordWheelCanvas(
          key: ValueKey('puzzle_ww_${question.id}'),
          payload: question.wordWheelPayload!,
          isLocked: isLocked,
          onCompleted: onPuzzleCompleted,
          onPurchaseHint: onPurchaseHint,
        );
      case QuestionType.miniCrossword:
        return MiniCrosswordGrid(
          key: ValueKey('puzzle_mc_${question.id}'),
          payload: question.miniCrosswordPayload!,
          isLocked: isLocked,
          onCompleted: onPuzzleCompleted,
          onPurchaseHint: onPurchaseHint,
        );
      case QuestionType.letterTiles:
        return LetterTilesRack(
          key: ValueKey('puzzle_lt_${question.id}'),
          payload: question.letterTilesPayload!,
          isLocked: isLocked,
          onCompleted: onPuzzleCompleted,
          onPurchaseHint: onPurchaseHint,
        );
      case QuestionType.sequenceOrder:
        return VerseSequenceBuilder(
          key: ValueKey('puzzle_seq_${question.id}'),
          payload: question.sequenceOrderPayload!,
          isLocked: isLocked,
          onCompleted: onPuzzleCompleted,
          onPurchaseHint: onPurchaseHint,
        );
      case QuestionType.matchPairs:
        return MatchPairsBoard(
          key: ValueKey('puzzle_mp_${question.id}'),
          payload: question.matchPairsPayload!,
          isLocked: isLocked,
          onCompleted: onPuzzleCompleted,
          onPurchaseHint: onPurchaseHint,
        );
      case QuestionType.trueFalseSwipe:
        return TrueFalseSwipeCard(
          key: ValueKey('puzzle_tf_${question.id}'),
          payload: question.trueFalseSwipePayload!,
          isLocked: isLocked,
          onCompleted: onPuzzleCompleted,
        );
    }
  }
}
