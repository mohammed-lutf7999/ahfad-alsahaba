import 'package:flutter/material.dart';

import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/daily_habit_models.dart';
import '../../../data/models/share_card_data_model.dart';
import '../../../data/services/profile_service.dart';
import '../../widgets/royal_coin_icon.dart';
import '../../widgets/share_action_bottom_sheet.dart';

/// Hero card for today's Unified Daily Challenge («تحدي اليوم الموحّد»).
class DailyChallengeHeroCard extends StatelessWidget {
  final DailyHabitState state;
  final VoidCallback onStart;

  const DailyChallengeHeroCard({
    super.key,
    required this.state,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final accent = theme.sovereignAccent;
    final rec = state.todayRecord;
    final done = rec != null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [theme.surfaceElevated, theme.surfaceCard],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, color: accent, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تحدي اليوم الموحّد (${state.todayDateKey})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    color: Color(0xFFFFF8E1),
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            done
                ? 'أتممتَ جولة اليوم بنتيجة ${rec.correctCount}/${rec.totalQuestions} (${rec.stars}★) و+${rec.score} نقطة مجد!'
                : '10 أسئلة متنوعة موحّدة لجميع الفرسان اليوم — أتمّها لرفع سلسلتك اليومية وحصد ما يصل إلى +120 ديناراً!',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: theme.textMuted,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          if (!done)
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                key: const ValueKey('daily_challenge_start_btn'),
                onPressed: onStart,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: theme.onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'ابدأ تحدي اليوم الآن ⚔️',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      key: const ValueKey('daily_challenge_share_btn'),
                      onPressed: () {
                        final prof = ProfileService.instance.activeProfile;
                        ShareActionBottomSheet.show(
                          context,
                          ShareCardData.soloQuiz(
                            categoryName: 'تحدي اليوم الموحّد',
                            levelNumber: state.dailyStreak.clamp(1, 999),
                            correctAnswers: rec.correctCount,
                            totalQuestions: rec.totalQuestions,
                            totalScore: rec.score,
                            stars: rec.stars,
                            playerName: prof?.name ?? 'فارس الأحفاد',
                            playerRank: prof?.effectiveTitle ?? '',
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: theme.onAccent,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'شارك إنجاز اليوم ✨',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: onStart,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: accent.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'إعادة',
                      style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Progress card for a single Weekly Quest item.
class WeeklyQuestProgressCard extends StatelessWidget {
  final WeeklyQuestItem quest;
  final VoidCallback onClaim;

  const WeeklyQuestProgressCard({
    super.key,
    required this.quest,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final accent = theme.sovereignAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: quest.canClaim
              ? accent.withValues(alpha: 0.85)
              : accent.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quest.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      quest.subtitle,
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
              const SizedBox(width: 8),
              if (quest.claimed)
                const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80), size: 24)
              else if (quest.canClaim)
                SizedBox(
                  height: 36,
                  child: ElevatedButton(
                    key: ValueKey('claim_quest_${quest.type.wireKey}'),
                    onPressed: onClaim,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: theme.onAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'استلام +${quest.rewardCoins}',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const RoyalCoinIcon(size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '+${quest.rewardCoins}',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        color: accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: quest.ratio,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(
                quest.isCompleted ? const Color(0xFF4ADE80) : accent,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${quest.progress} / ${quest.target}',
            textAlign: TextAlign.left,
            style: TextStyle(
              fontFamily: 'Cairo',
              color: theme.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Grand Weekly Chest card unlocked when all 4 Weekly Quests are complete.
class GrandWeeklyChestCard extends StatelessWidget {
  final DailyHabitState state;
  final VoidCallback onClaim;

  const GrandWeeklyChestCard({
    super.key,
    required this.state,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final accent = theme.sovereignAccent;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.22),
            theme.surfaceCard.withValues(alpha: 0.95),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.7), width: 1.4),
      ),
      child: Row(
        children: [
          Icon(Icons.workspace_premium_rounded, color: accent, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'صندوق الأسبوع الملكي 👑',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: Color(0xFFFFF8E1),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  state.grandChestClaimed
                      ? 'تم استلام مكافأة هذا الأسبوع بنجاح ✓'
                      : 'أتمّ جميع المهام الأربع لتحصد +${DailyHabitState.grandWeeklyChestCoins} ديناراً!',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: theme.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          if (state.canClaimGrandChest)
            SizedBox(
              height: 40,
              child: ElevatedButton(
                key: const ValueKey('claim_grand_weekly_chest_btn'),
                onPressed: onClaim,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: theme.onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'فتح ✨',
                  style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w900),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
