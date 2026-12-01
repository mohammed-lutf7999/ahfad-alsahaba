import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/daily_habit_models.dart';
import '../../../data/models/question_model.dart';
import '../../../data/models/share_card_data_model.dart';
import '../../../data/services/daily_challenge_service.dart';
import '../../../data/services/profile_service.dart';
import '../../widgets/royal_coin_icon.dart';
import '../../widgets/share_action_bottom_sheet.dart';

/// Fast, self-contained 10-question Unified Daily Challenge runner.
class DailyChallengeQuizScreen extends StatefulWidget {
  const DailyChallengeQuizScreen({super.key});

  @override
  State<DailyChallengeQuizScreen> createState() =>
      _DailyChallengeQuizScreenState();
}

class _DailyChallengeQuizScreenState extends State<DailyChallengeQuizScreen> {
  List<Question> _questions = const [];
  bool _loading = true;
  int _index = 0;
  int _correctCount = 0;
  int? _selectedOption;
  DailyChallengeRecord? _completedRecord;
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      final loaded = await DailyChallengeService.instance.loadTodayQuestions();
      if (!mounted) return;
      setState(() {
        _questions = loaded;
        _loading = false;
      });
    } catch (e) {
      debugPrint('DailyChallengeQuizScreen load error: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectAnswer(int optionIndex) {
    if (_selectedOption != null || _completedRecord != null) return;
    final question = _questions[_index];
    final isCorrect = optionIndex == question.correctAnswerIndex;
    setState(() {
      _selectedOption = optionIndex;
      if (isCorrect) _correctCount++;
    });

    if (isCorrect) {
      unawaited(SoundService().playCorrect());
      unawaited(HapticService.instance.correct());
    } else {
      unawaited(SoundService().playWrong());
      unawaited(HapticService.instance.wrong());
    }

    _advanceTimer?.cancel();
    _advanceTimer = Timer(const Duration(milliseconds: 700), () async {
      if (!mounted) return;
      if (_index + 1 < _questions.length) {
        setState(() {
          _index++;
          _selectedOption = null;
        });
        return;
      }
      final rec = await DailyChallengeService.instance.completeTodayChallenge(
        correctCount: _correctCount,
        totalQuestions: _questions.length,
      );
      if (!mounted) return;
      if (rec.stars >= 1) {
        unawaited(SoundService().playVictory());
        unawaited(HapticService.instance.victoryPulse());
      } else {
        unawaited(SoundService().playDefeat());
        unawaited(HapticService.instance.defeatPulse());
      }
      setState(() => _completedRecord = rec);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final accent = theme.sovereignAccent;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.deepBackground,
        body: Container(
          decoration: BoxDecoration(gradient: theme.backgroundGradient),
          child: SafeArea(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: accent))
                : _questions.isEmpty
                    ? _buildEmptyState(theme, accent)
                    : _completedRecord != null
                        ? _buildResultView(theme, accent, _completedRecord!)
                        : _buildQuestionView(theme, accent),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(AppCustomTheme theme, Color accent) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'تعذّر تحميل أسئلة تحدي اليوم حالياً',
            style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 16),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: theme.onAccent,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            child: const Text('العودة', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionView(AppCustomTheme theme, Color accent) {
    final q = _questions[_index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
              Expanded(
                child: Text(
                  'تحدي اليوم • ${_index + 1} / ${_questions.length}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: accent,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF4ADE80).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '✓ $_correctCount',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    color: Color(0xFF4ADE80),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_index + 1) / _questions.length,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.surfaceCard.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Text(
              q.questionText,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Color(0xFFFFF8E1),
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView.separated(
              itemCount: q.options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                var border = accent.withValues(alpha: 0.32);
                var fill = theme.surfaceCard.withValues(alpha: 0.85);
                if (_selectedOption != null) {
                  if (i == q.correctAnswerIndex) {
                    border = const Color(0xFF4ADE80);
                    fill = const Color(0xFF14532D).withValues(alpha: 0.85);
                  } else if (i == _selectedOption) {
                    border = const Color(0xFFF87171);
                    fill = const Color(0xFF7F1D1D).withValues(alpha: 0.85);
                  }
                }
                return GestureDetector(
                  onTap: () => _selectAnswer(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border, width: 1.5),
                    ),
                    child: Text(
                      q.options[i],
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultView(
    AppCustomTheme theme,
    Color accent,
    DailyChallengeRecord rec,
  ) {
    final prof = ProfileService.instance.activeProfile;
    final state = DailyChallengeService.instance.getState();
    final passed = rec.stars >= 1;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: theme.surfaceCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: passed ? accent.withValues(alpha: 0.7) : const Color(0xFFF87171),
              width: 1.6,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                passed ? Icons.bolt_rounded : Icons.refresh_rounded,
                color: passed ? accent : const Color(0xFFFCA5A5),
                size: 54,
              ),
              const SizedBox(height: 8),
              Text(
                passed ? 'أتممتَ تحدي اليوم الموحّد! ⚔️' : 'لم تجتز تحدي اليوم بعد!',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Cairo', color: Color(0xFFFFF8E1), fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                passed
                    ? '${rec.correctCount} / ${rec.totalQuestions} إجابة صحيحة • +${rec.score} نقطة مجد'
                    : '${rec.correctCount} / ${rec.totalQuestions} — تحتاج 5 إجابات صحيحة على الأقل لنيل النجمة والمكافأة!',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Cairo', color: theme.textMuted, fontSize: 14),
              ),
              if (rec.coinsAwarded > 0) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const RoyalCoinIcon(size: 20),
                    const SizedBox(width: 6),
                    Text(
                      '+${rec.coinsAwarded} دينار مكافأة اليوم',
                      style: TextStyle(fontFamily: 'Cairo', color: accent, fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: passed
                      ? () => _shareResult(rec, prof, state.dailyStreak)
                      : _restartQuiz,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: theme.onAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    passed ? Icons.share_rounded : Icons.replay_rounded,
                    size: 19,
                  ),
                  label: Text(
                    passed ? 'شارك إنجاز تحدي اليوم ⚔️' : 'أعد المحاولة الآن ⚔️',
                    style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'العودة إلى مهام الأسبوع',
                    style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _restartQuiz() => setState(() {
        _index = 0;
        _correctCount = 0;
        _selectedOption = null;
        _completedRecord = null;
      });

  void _shareResult(DailyChallengeRecord rec, dynamic prof, int streak) {
    ShareActionBottomSheet.show(
      context,
      ShareCardData.soloQuiz(
        categoryName: 'تحدي اليوم الموحّد',
        levelNumber: streak.clamp(1, 999),
        correctAnswers: rec.correctCount,
        totalQuestions: rec.totalQuestions,
        totalScore: rec.score,
        stars: rec.stars,
        playerName: (prof?.name as String?) ?? 'فارس الأحفاد',
        playerRank: (prof?.effectiveTitle as String?) ?? '',
      ),
    );
  }
}
