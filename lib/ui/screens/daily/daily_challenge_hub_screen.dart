import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/daily_habit_models.dart';
import '../../../data/services/daily_challenge_service.dart';
import 'daily_challenge_cards.dart';
import 'daily_challenge_quiz_screen.dart';

/// Unified Daily Challenge («تحدي اليوم الموحّد») & Friday-resetting Weekly Quests
/// Hub («مهام الأسبوع الذهبية») wired directly to `sahaba://quick-challenge`.
class DailyChallengeHubScreen extends StatefulWidget {
  const DailyChallengeHubScreen({super.key});

  @override
  State<DailyChallengeHubScreen> createState() =>
      _DailyChallengeHubScreenState();
}

class _DailyChallengeHubScreenState extends State<DailyChallengeHubScreen> {
  Timer? _countdownTimer;
  Duration _remainingToMidnight = _computeRemainingToMidnight();

  static Duration _computeRemainingToMidnight() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return tomorrow.difference(now);
  }

  @override
  void initState() {
    super.initState();
    DailyChallengeService.instance.addListener(_onHabitChanged);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _remainingToMidnight = _computeRemainingToMidnight());
    });
  }

  @override
  void dispose() {
    DailyChallengeService.instance.removeListener(_onHabitChanged);
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _onHabitChanged() {
    if (mounted) setState(() {});
  }

  String _formatCountdown(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final h = safe.inHours.toString().padLeft(2, '0');
    final m = (safe.inMinutes % 60).toString().padLeft(2, '0');
    final s = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> _openDailyQuiz() async {
    unawaited(SoundService().playClick());
    unawaited(HapticService.instance.tap());
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const DailyChallengeQuizScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _claimQuest(WeeklyQuestItem quest) async {
    final coins =
        await DailyChallengeService.instance.claimQuestReward(quest.type);
    if (coins <= 0 || !mounted) return;
    unawaited(SoundService().playChestOpen());
    unawaited(HapticService.instance.chestOpen());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'تم استلام +$coins دينار من مهمة «${quest.title}» ✨',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
        ),
      );
  }

  Future<void> _claimGrandChest() async {
    final coins = await DailyChallengeService.instance.claimGrandWeeklyChest();
    if (coins <= 0 || !mounted) return;
    unawaited(SoundService().playVictory());
    unawaited(HapticService.instance.victoryPulse());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '👑 فُتح صندوق الأسبوع الملكي! +$coins دينار أُضيفت لرصيدك',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final accent = theme.sovereignAccent;
    final state = DailyChallengeService.instance.getState();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.deepBackground,
        body: Container(
          decoration: BoxDecoration(gradient: theme.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(theme, accent, state.dailyStreak),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DailyChallengeHeroCard(
                          state: state,
                          onStart: _openDailyQuiz,
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'مهام الأسبوع الذهبية 🗓️',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  color: accent,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${state.completedWeeklyCount} / ${state.weeklyQuests.length} مكتملة',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                color: theme.textMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (final quest in state.weeklyQuests)
                          WeeklyQuestProgressCard(
                            quest: quest,
                            onClaim: () => _claimQuest(quest),
                          ),
                        const SizedBox(height: 8),
                        GrandWeeklyChestCard(
                          state: state,
                          onClaim: _claimGrandChest,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppCustomTheme theme, Color accent, int streak) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              unawaited(SoundService().playBack());
              Navigator.pop(context);
            },
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تحدي اليوم ومهام الأسبوع',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: accent,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'يتجدد تلقائياً بعد ${_formatCountdown(_remainingToMidnight)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: theme.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.orangeAccent.withValues(alpha: 0.6),
              ),
            ),
            child: Text(
              '🔥 $streak',
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.orangeAccent,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
