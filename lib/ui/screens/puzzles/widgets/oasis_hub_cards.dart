import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/puzzle_oasis_models.dart';
import '../../../../data/models/puzzle_payload_models.dart';
import '../../../widgets/royal_coin_icon.dart';

/// Compact 3-pill summary bar for stars, daily streak, and cleared stages.
class OasisStatsStrip extends StatelessWidget {
  final OasisProfileState state;
  final int totalStages;

  const OasisStatsStrip({
    super.key,
    required this.state,
    required this.totalStages,
  });

  @override
  Widget build(BuildContext context) {
    final maxStars = totalStages * 3;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: _StatPill(
              icon: Icons.star_rounded,
              iconColor: const Color(0xFFFFD700),
              label: '${state.totalStars}/$maxStars نجمة',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatPill(
              icon: Icons.local_fire_department_rounded,
              iconColor: const Color(0xFFF97316),
              label: 'سلسلة ${state.dailyStreak} يوم',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatPill(
              icon: Icons.check_circle_rounded,
              iconColor: const Color(0xFF4ADE80),
              label: '${state.completedStageCount}/$totalStages مرحلة',
            ),
          ),
        ],
      ),
    );
  }
}

/// Highlighted daily golden puzzle card at the top of the Oasis hub.
class OasisDailyCard extends StatelessWidget {
  final OasisStage daily;
  final bool completed;
  final VoidCallback onTap;

  const OasisDailyCard({
    super.key,
    required this.daily,
    required this.completed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.sovereignAccent.withValues(alpha: 0.25),
            theme.surfaceCard.withValues(alpha: 0.92),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.sovereignAccent.withValues(alpha: 0.75),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: theme.buttonGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.wb_sunny_rounded,
              color: theme.onAccent,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'لغز اليوم الذهبي ✨',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: theme.sovereignAccent,
                  ),
                ),
                Text(
                  daily.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: theme.textLight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 40,
            child: ElevatedButton(
              key: const ValueKey('oasis_daily_play_btn'),
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: completed
                    ? const Color(0xFF15803D)
                    : theme.sovereignAccent,
                foregroundColor: completed ? Colors.white : theme.onAccent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                completed ? 'مكتمل ✓' : '+25 دينار',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Oasis stage card showing mode icon, stars, and dinar reward.
class OasisStageCard extends StatelessWidget {
  final OasisStage stage;
  final int stars;
  final VoidCallback onTap;

  const OasisStageCard({
    super.key,
    required this.stage,
    required this.stars,
    required this.onTap,
  });

  static IconData iconForMode(QuestionType mode) {
    switch (mode) {
      case QuestionType.wordWheel:
        return Icons.donut_large_rounded;
      case QuestionType.miniCrossword:
        return Icons.grid_on_rounded;
      case QuestionType.letterTiles:
        return Icons.view_module_rounded;
      case QuestionType.sequenceOrder:
        return Icons.format_list_numbered_rtl_rounded;
      case QuestionType.matchPairs:
        return Icons.compare_arrows_rounded;
      case QuestionType.trueFalseSwipe:
        return Icons.swipe_rounded;
      case QuestionType.mcq:
        return Icons.quiz_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    return Card(
      key: ValueKey('oasis_stage_${stage.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      color: theme.surfaceCard.withValues(alpha: 0.85),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: stars > 0
              ? theme.sovereignAccent.withValues(alpha: 0.65)
              : theme.sovereignAccent.withValues(alpha: 0.25),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: theme.sovereignAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.sovereignAccent.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  iconForMode(stage.primaryMode),
                  color: theme.sovereignAccent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${stage.index}. ${stage.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: theme.textLight,
                      ),
                    ),
                    Text(
                      '${stage.primaryMode.arabicLabel} • ${stage.questions.length} ألغاز',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        color: theme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(3, (i) {
                      return Icon(
                        i < stars
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 16,
                        color: i < stars
                            ? const Color(0xFFFFD700)
                            : theme.textMuted.withValues(alpha: 0.4),
                      );
                    }),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RoyalCoinIcon(size: 12),
                      const SizedBox(width: 3),
                      Text(
                        stars > 0 ? 'مفتوحة' : '+${stage.rewardDinars}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: theme.sovereignAccent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;

  const _StatPill({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: theme.surfaceCard.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.sovereignAccent.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: theme.textLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
