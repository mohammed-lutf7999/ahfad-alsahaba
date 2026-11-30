import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/conquest/conquest_models.dart';
import '../../../../data/models/share_card_data_model.dart';
import '../../../../data/services/profile_service.dart';
import '../../../widgets/royal_coin_icon.dart';
import '../../../widgets/share_action_bottom_sheet.dart';

/// Post-battle result view for Conquest Campaign stages (victory, 3-shield boss
/// defeat with 1-line Quick Correction Card, and instant «أعد الكرّة ⚔️»).
class ConquestBattleResultView extends StatelessWidget {
  final ConquestStage stage;
  final ConquestStageOutcome outcome;
  final int correctCount;
  final int totalQuestions;
  final bool bossShieldsDepleted;
  final String? lastQuickCorrection;
  final VoidCallback onRetry;
  final VoidCallback onReturnToMap;

  const ConquestBattleResultView({
    super.key,
    required this.stage,
    required this.outcome,
    required this.correctCount,
    required this.totalQuestions,
    required this.bossShieldsDepleted,
    this.lastQuickCorrection,
    required this.onRetry,
    required this.onReturnToMap,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final passed = outcome.passed;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: passed
                    ? [customTheme.surfaceElevated, customTheme.deepBackground]
                    : const [Color(0xFF5C1515), Color(0xFF220909)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: passed
                    ? customTheme.sovereignAccent
                    : const Color(0xFFF87171),
                width: 1.8,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  passed
                      ? Icons.military_tech_rounded
                      : Icons.shield_outlined,
                  size: 56,
                  color: passed
                      ? const Color(0xFFFFD700)
                      : const Color(0xFFFCA5A5),
                ),
                const SizedBox(height: 10),
                Text(
                  passed
                      ? (stage.isBoss ? 'نصرٌ تاريخيٌّ مبين!' : 'فُتحت المرحلة بنجاح!')
                      : (bossShieldsDepleted
                          ? 'انكسرت دروع الصمود الثلاثة!'
                          : 'لم يكتمل الفتح بعد'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFFFF8E1),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${stage.title} • $correctCount / $totalQuestions إجابة صحيحة',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    color: Color(0xFFE2E8F0),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (i) {
                    final filled = i < outcome.starsEarned;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Icon(
                        filled ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 38,
                        color: filled
                            ? const Color(0xFFFFD700)
                            : Colors.white.withValues(alpha: 0.25),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 16),
                if (passed)
                  _rewardRow(
                    leading: const RoyalCoinIcon(size: 18),
                    text: outcome.coinsAwarded > 0
                        ? '+${outcome.coinsAwarded} دينار ذهبي أُضيفت لرصيدك'
                        : (outcome.bestStars >= 3
                            ? 'مرحلة مكتملة بـ 3 نجوم — تدريب حر بلا تضخم عملات'
                            : 'أكملت المرحلة سابقاً — حقّق 3 نجوم للحصول على +30 ديناراً إضافياً'),
                  ),
                if (outcome.newlyUnlockedTitle != null) ...[
                  const SizedBox(height: 8),
                  _rewardRow(
                    icon: Icons.workspace_premium_rounded,
                    color: const Color(0xFFC084FC),
                    text: 'لقب جديد: ${outcome.newlyUnlockedTitle}',
                  ),
                ],
                if (outcome.newlyUnlockedScroll != null) ...[
                  const SizedBox(height: 8),
                  _rewardRow(
                    icon: Icons.menu_book_rounded,
                    color: const Color(0xFF38BDF8),
                    text: 'مخطوطة تاريخية: ${outcome.newlyUnlockedScroll}',
                  ),
                ],
                if (outcome.newlyUnlockedFrame != null) ...[
                  const SizedBox(height: 8),
                  _rewardRow(
                    icon: Icons.auto_awesome_rounded,
                    color: const Color(0xFF4ADE80),
                    text: 'إطار الفصل الكامل (30/30): ${outcome.newlyUnlockedFrame}',
                  ),
                ],
                if (outcome.newlyUnlockedChapter != null) ...[
                  const SizedBox(height: 8),
                  _rewardRow(
                    icon: Icons.map_rounded,
                    color: const Color(0xFFFFD700),
                    text:
                        'انقشع الضباب! فُتح الفصل ${outcome.newlyUnlockedChapter} على الخريطة',
                  ),
                ],
              ],
            ),
          ),

          // 1-Line Quick Correction Card on defeat / boss shield break
          if (!passed &&
              lastQuickCorrection != null &&
              lastQuickCorrection!.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              key: const ValueKey('conquest_quick_correction_card'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFFFBBF24).withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_rounded,
                    color: Color(0xFFFBBF24),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'بطاقة التصحيح السريع',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFDE68A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          lastQuickCorrection!,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            height: 1.5,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),
          if (passed) ...[
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const ValueKey('conquest_share_victory_btn'),
                onPressed: () {
                  final prof = ProfileService.instance.activeProfile;
                  ShareActionBottomSheet.show(
                    context,
                    ShareCardData.conquestVictory(
                      stageTitle: stage.title,
                      isBoss: stage.isBoss,
                      stars: outcome.starsEarned,
                      correctCount: correctCount,
                      totalQuestions: totalQuestions,
                      coinsAwarded: outcome.coinsAwarded,
                      playerName: prof?.name ?? 'فارس الأحفاد',
                      playerRank: prof?.effectiveTitle ?? '',
                      unlockedTitle: outcome.newlyUnlockedTitle,
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFFD700),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  side: const BorderSide(color: Color(0xFFFFD700), width: 1.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.share_rounded, size: 19),
                label: const Text(
                  'شارك انتصارك وتحدَّ أصدقاءك ⚔️',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            height: 52,
            child: ElevatedButton(
              key: const ValueKey('conquest_retry_btn'),
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: customTheme.sovereignAccent,
                foregroundColor: customTheme.onAccent,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'أعد الكرّة ⚔️',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton(
              key: const ValueKey('conquest_return_map_btn'),
              onPressed: onReturnToMap,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFFF8E1),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                side: BorderSide(
                  color: customTheme.sovereignAccent.withValues(alpha: 0.7),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'العودة إلى خريطة الفتوحات 🗺️',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rewardRow({
    IconData? icon,
    Color? color,
    Widget? leading,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          leading ?? Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFFFF8E1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
