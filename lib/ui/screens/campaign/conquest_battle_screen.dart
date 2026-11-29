import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/conquest/conquest_models.dart';
import '../../../data/models/question_model.dart';
import '../../../data/services/conquest/conquest_campaign_service.dart';
import 'widgets/conquest_battle_question_card.dart';
import 'widgets/conquest_battle_result_sheet.dart';

/// Gameplay screen for Conquest Campaign normal stages (6 Qs) and Boss stages
/// (`5` & `10`: 8 Qs + «3 دروع صمود 🛡️🛡️🛡️» + 1-line Quick Correction Card +
/// instant «أعد الكرّة ⚔️»).
class ConquestBattleScreen extends StatefulWidget {
  final ConquestStage stage;

  /// Optional test injection to bypass asset I/O in deterministic widget tests.
  @visibleForTesting
  final List<Question>? questionsOverride;

  const ConquestBattleScreen({
    super.key,
    required this.stage,
    this.questionsOverride,
  });

  @override
  State<ConquestBattleScreen> createState() => _ConquestBattleScreenState();
}

class _ConquestBattleScreenState extends State<ConquestBattleScreen> {
  List<Question> _questions = const [];
  bool _isLoading = true;
  bool _loadFailed = false;
  int _currentIndex = 0;
  int _correctCount = 0;
  int _score = 0;
  int _remainingShields = 0;

  int? _selectedOptionIndex;
  bool _isAnswered = false;
  String? _activeQuickCorrection;
  bool _bossShieldsDepleted = false;
  bool _isFinishing = false;
  Future<void>? _finishFuture;
  ConquestStageOutcome? _outcome;

  Timer? _autoAdvanceTimer;

  @override
  void initState() {
    super.initState();
    _remainingShields = widget.stage.bossShields;
    _loadQuestions();
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final loaded = widget.questionsOverride != null
          ? List<Question>.from(widget.questionsOverride!)
          : await ConquestCampaignService.instance.loadQuestionsForStage(
              widget.stage.chapterId,
              widget.stage.stageNumber,
            );
      if (!mounted) return;
      setState(() {
        _questions = loaded;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('ConquestBattleScreen loadQuestions error: $e');
      if (!mounted) return;
      setState(() {
        _questions = const [];
        _loadFailed = true;
        _isLoading = false;
      });
    }
  }

  void _restartBattle() {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
    setState(() {
      _currentIndex = 0;
      _correctCount = 0;
      _score = 0;
      _remainingShields = widget.stage.bossShields;
      _selectedOptionIndex = null;
      _isAnswered = false;
      _activeQuickCorrection = null;
      _bossShieldsDepleted = false;
      _isFinishing = false;
      _finishFuture = null;
      _outcome = null;
    });
  }

  Future<void> _handleSelectOption(int index) async {
    if (_isAnswered ||
        _outcome != null ||
        _isFinishing ||
        _currentIndex >= _questions.length) {
      return;
    }

    final question = _questions[_currentIndex];
    final isCorrect = index == question.correctAnswerIndex;

    _autoAdvanceTimer?.cancel();

    setState(() {
      _selectedOptionIndex = index;
      _isAnswered = true;
      if (isCorrect) {
        _correctCount++;
        _score += widget.stage.isBoss ? 150 : 100;
        _activeQuickCorrection = null;
      } else {
        _activeQuickCorrection = (question.explanation != null &&
                question.explanation!.trim().isNotEmpty)
            ? question.explanation!.trim()
            : 'الإجابة الصحيحة هي: ${question.options[question.correctAnswerIndex]}';
        if (widget.stage.isBoss && _remainingShields > 0) {
          _remainingShields--;
        }
      }
    });

    if (isCorrect) {
      unawaited(SoundService().playCorrect());
      unawaited(HapticService.instance.correct());
      _autoAdvanceTimer = Timer(const Duration(milliseconds: 850), () {
        if (mounted) _advanceOrFinish();
      });
    } else {
      final sfx = widget.stage.isBoss
          ? SoundService().playShieldBreak()
          : SoundService().playWrong();
      unawaited(sfx);
      unawaited(widget.stage.isBoss ? HapticService.instance.shieldBreak() : HapticService.instance.wrong());
      if (widget.stage.isBoss && _remainingShields <= 0) {
        _bossShieldsDepleted = true;
        await _finishBattle();
      }
    }
  }

  Future<void> _advanceOrFinish() async {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
    if (_currentIndex + 1 < _questions.length) {
      setState(() {
        _currentIndex++;
        _selectedOptionIndex = null;
        _isAnswered = false;
        _activeQuickCorrection = null;
      });
      return;
    }
    await _finishBattle();
  }

  Future<void> _finishBattle() {
    if (_outcome != null) return Future<void>.value();
    if (_isFinishing && _finishFuture != null) return _finishFuture!;
    _isFinishing = true;
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
    final future = _executeFinishBattle();
    _finishFuture = future;
    return future;
  }

  Future<void> _executeFinishBattle() async {
    try {
      final outcome = await ConquestCampaignService.instance.recordStageResult(
        chapterId: widget.stage.chapterId,
        stageNumber: widget.stage.stageNumber,
        correctCount: _correctCount,
        totalQuestions: _questions.length,
        score: _score,
        bossShieldsDepleted: _bossShieldsDepleted,
      );
      if (!mounted) return;
      unawaited(outcome.passed
          ? (widget.stage.isBoss ? SoundService().playVictory() : SoundService().playLevelComplete())
          : SoundService().playDefeat());
      unawaited(outcome.passed ? HapticService.instance.victoryPulse() : HapticService.instance.defeatPulse());
      setState(() => _outcome = outcome);
    } finally {
      _isFinishing = false;
      _finishFuture = null;
    }
  }

  Future<void> _handleExit() async {
    final awaitingFinalFinish = _outcome == null &&
        _questions.isNotEmpty &&
        ((_isAnswered && _currentIndex + 1 >= _questions.length) ||
            _isFinishing);
    if (awaitingFinalFinish) await _finishBattle();
    if (mounted) Navigator.pop(context, _outcome);
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_handleExit());
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: customTheme.deepBackground,
          body: Container(
            decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
            child: SafeArea(
              child: Column(
                children: [
                  _buildTopBar(customTheme),
                  Expanded(child: _buildBody(customTheme)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(AppCustomTheme customTheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('battle_back_btn'),
            onPressed: () {
              unawaited(SoundService().playBack());
              unawaited(HapticService.instance.tap());
              unawaited(_handleExit());
            },
            icon: const Icon(Icons.close_rounded, color: Color(0xFFFFF8E1)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.stage.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFFF8E1),
                  ),
                ),
                Text(
                  '${widget.stage.hijriDate} • السؤال ${(_currentIndex + 1).clamp(1, _questions.isEmpty ? 1 : _questions.length)}/${_questions.length}',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    color: Color(0xFFFDE68A),
                  ),
                ),
              ],
            ),
          ),
          if (widget.stage.isBoss)
            Container(
              key: const ValueKey('boss_shields_hud'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF450A0A).withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.65),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final intact = i < _remainingShields;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      intact ? Icons.shield_rounded : Icons.shield_outlined,
                      size: 18,
                      color: intact
                          ? const Color(0xFFFFD700)
                          : Colors.white.withValues(alpha: 0.25),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(AppCustomTheme customTheme) {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: customTheme.sovereignAccent));
    }

    if (_questions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _loadFailed ? Icons.cloud_off_rounded : Icons.hourglass_top_rounded,
                color: customTheme.sovereignAccent,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                _loadFailed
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
                  onPressed: _loadFailed ? _loadQuestions : () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: customTheme.sovereignAccent,
                    foregroundColor: customTheme.onAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  ),
                  child: Text(
                    _loadFailed ? 'إعادة المحاولة' : 'العودة للخريطة',
                    style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_outcome != null) {
      return ConquestBattleResultView(
        stage: widget.stage,
        outcome: _outcome!,
        correctCount: _correctCount,
        totalQuestions: _questions.length,
        bossShieldsDepleted: _bossShieldsDepleted,
        lastQuickCorrection: _activeQuickCorrection,
        onRetry: _restartBattle,
        onReturnToMap: () => Navigator.pop(context, _outcome),
      );
    }

    return ConquestBattleQuestionCard(
      question: _questions[_currentIndex],
      currentIndex: _currentIndex,
      totalQuestions: _questions.length,
      selectedOptionIndex: _selectedOptionIndex,
      isAnswered: _isAnswered,
      activeQuickCorrection: _activeQuickCorrection,
      onSelectOption: _handleSelectOption,
      onNextQuestion: _advanceOrFinish,
    );
  }
}
