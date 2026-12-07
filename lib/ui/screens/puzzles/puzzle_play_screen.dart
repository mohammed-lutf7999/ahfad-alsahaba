import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_oasis_models.dart';
import '../../../data/services/profile_service.dart';
import '../../../data/services/puzzle_oasis_service.dart';
import '../../widgets/puzzles/puzzle_stage_dispatcher.dart';
import '../../widgets/royal_coin_icon.dart';
import 'widgets/oasis_result_card.dart';

/// Focused interactive arena for playing a stage in «واحة الألغاز والكلمات».
class PuzzlePlayScreen extends StatefulWidget {
  final OasisStage stage;
  final bool isDailyAttempt;

  const PuzzlePlayScreen({
    super.key,
    required this.stage,
    this.isDailyAttempt = false,
  });

  @override
  State<PuzzlePlayScreen> createState() => _PuzzlePlayScreenState();
}

class _PuzzlePlayScreenState extends State<PuzzlePlayScreen> {
  final Stopwatch _stopwatch = Stopwatch();
  int _index = 0;
  int _correctCount = 0;
  int _bonusWords = 0;
  bool _answered = false;
  bool _lastCorrect = false;
  OasisStageOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
  }

  @override
  void dispose() {
    _stopwatch.stop();
    super.dispose();
  }

  void _onPuzzleCompleted(PuzzleOutcome outcome) {
    if (_answered || _outcome != null) return;
    if (outcome.isCorrect) {
      _correctCount++;
      SoundService().playCorrect();
      unawaited(HapticService.instance.correct());
    } else {
      SoundService().playWrong();
      unawaited(HapticService.instance.wrong());
    }
    _bonusWords += outcome.bonusWordsFound;
    setState(() {
      _answered = true;
      _lastCorrect = outcome.isCorrect;
    });
  }

  Future<bool> _purchaseHint(int cost, String reason) async {
    final ok = await PuzzleOasisService.instance.purchaseHint(cost: cost);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تحتاج $cost ديناراً لاستخدام التلميح الذهبي 🪙',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (mounted) {
      setState(() {});
    }
    return ok;
  }

  Future<void> _advanceOrFinish() async {
    SoundService().playClick();
    if (_index + 1 < widget.stage.questions.length) {
      setState(() {
        _index++;
        _answered = false;
        _lastCorrect = false;
      });
      return;
    }
    _stopwatch.stop();
    final res = await PuzzleOasisService.instance.recordStageCompletion(
      stage: widget.stage,
      correctCount: _correctCount,
      totalQuestions: widget.stage.questions.length,
      elapsedMs: _stopwatch.elapsedMilliseconds,
      bonusWordsFoundInRun: _bonusWords,
      isDailyAttempt: widget.isDailyAttempt,
    );
    if (mounted) setState(() => _outcome = res);
  }

  void _restart() {
    _stopwatch
      ..reset()
      ..start();
    setState(() {
      _index = 0;
      _correctCount = 0;
      _bonusWords = 0;
      _answered = false;
      _lastCorrect = false;
      _outcome = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final coins = ProfileService.instance.activeProfile?.coins ?? 0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.deepBackground,
        body: Container(
          decoration: BoxDecoration(gradient: theme.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                _buildTopBar(theme, coins),
                Expanded(
                  child: _outcome != null
                      ? OasisResultCard(
                          outcome: _outcome!,
                          onRetry: _restart,
                          onDone: () => Navigator.pop(context, _outcome),
                        )
                      : _buildPuzzleBody(theme),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(AppCustomTheme theme, int coins) {
    final total = widget.stage.questions.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
            color: theme.sovereignAccent,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.stage.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: theme.textLight,
                  ),
                ),
                Text(
                  'اللغز ${_index + 1} من $total • ${widget.stage.primaryMode.arabicLabel}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    color: theme.sovereignAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: theme.surfaceCard.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.sovereignAccent.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const RoyalCoinIcon(size: 14),
                const SizedBox(width: 4),
                Text(
                  '$coins',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: theme.sovereignAccent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPuzzleBody(AppCustomTheme theme) {
    final question = widget.stage.questions[_index];
    final explanation = question.explanation ?? '';
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.surfaceCard.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.sovereignAccent.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              question.questionText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                height: 1.5,
                color: theme.textLight,
              ),
            ),
          ),
          const SizedBox(height: 14),
          PuzzleStageDispatcher(
            key: ValueKey('oasis_puzzle_${question.id}_$_index'),
            question: question,
            isLocked: _answered,
            onPuzzleCompleted: _onPuzzleCompleted,
            onPurchaseHint: _purchaseHint,
            mcqFallbackBuilder: (_) => const SizedBox.shrink(),
          ),
          if (_answered) ...[
            const SizedBox(height: 14),
            if (explanation.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_lastCorrect
                          ? const Color(0xFF14532D)
                          : const Color(0xFF7F1D1D))
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _lastCorrect
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFFF87171),
                  ),
                ),
                child: Text(
                  explanation,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.5,
                    color: Color(0xFFFFF8E1),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                key: const ValueKey('oasis_next_puzzle_btn'),
                onPressed: _advanceOrFinish,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.sovereignAccent,
                  foregroundColor: theme.onAccent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _index + 1 < widget.stage.questions.length
                      ? 'اللغز التالي ←'
                      : 'عرض نتيجة المرحلة ✨',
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
}
