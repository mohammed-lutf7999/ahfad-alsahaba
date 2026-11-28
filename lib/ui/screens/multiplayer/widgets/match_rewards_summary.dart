import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../widgets/royal_coin_icon.dart';
import 'rematch_action_bar.dart';

/// Renders the victory/draw/defeat emblem, trophy & coin badges, scores card,
/// and incoming rematch status banners inside [GameMatchResultDialog].
class MatchRewardsSummary extends StatelessWidget {
  const MatchRewardsSummary({
    super.key,
    required this.isWinner,
    required this.isDraw,
    required this.effectiveDelta,
    required this.totalTrophies,
    required this.coinsEarned,
    required this.shieldConsumed,
    required this.xpBannerConsumed,
    required this.isFriendly,
    required this.myScore,
    required this.opponentScore,
    required this.opponentName,
    required this.rematchState,
    required this.countdown,
  });

  final bool isWinner;
  final bool isDraw;
  final int effectiveDelta;
  final int? totalTrophies;
  final int coinsEarned;
  final bool shieldConsumed;
  final bool xpBannerConsumed;
  final bool isFriendly;
  final int myScore;
  final int opponentScore;
  final String opponentName;
  final RematchUIState rematchState;
  final int countdown;

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final trophyColor = effectiveDelta >= 0 ? accent : const Color(0xFFF87171);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isDraw
              ? Icons.handshake
              : (isWinner ? Icons.emoji_events : Icons.sentiment_dissatisfied),
          size: 56,
          color: isDraw
              ? const Color(0xFF38BDF8)
              : (isWinner ? accent : const Color(0xFFF87171)),
        ),
        const SizedBox(height: 12),
        Text(
          isDraw ? 'تعادل!' : (isWinner ? '🎉 أنت الفائز!' : 'حظاً أوفر..'),
          style: TextStyle(
            color: isDraw
                ? const Color(0xFF38BDF8)
                : (isWinner
                    ? const Color(0xFF4ADE80)
                    : const Color(0xFFF87171)),
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: trophyColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: trophyColor.withValues(alpha: 0.5)),
              ),
              child: Text(
                '${effectiveDelta >= 0 ? "+$effectiveDelta" : "$effectiveDelta"} كأساً 🏆${totalTrophies != null ? " ($totalTrophies)" : ""}',
                style: TextStyle(
                  color: trophyColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
            if (coinsEarned > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.5),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RoyalCoinIcon(size: 16),
                      const SizedBox(width: 5),
                      Text(
                        '+$coinsEarned دنانير الفتح',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (isFriendly) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.tealAccent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.tealAccent.withValues(alpha: 0.45),
              ),
            ),
            child: const Text(
              'مباراة ودية — الكؤوس والدروع محمية 🛡️',
              style: TextStyle(
                color: Colors.tealAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
        if (shieldConsumed || xpBannerConsumed) ...[
          const SizedBox(height: 8),
          Text(
            shieldConsumed
                ? '🛡️ درع الحماية حمى كؤوسك وسلسلة انتصاراتك!'
                : '🚩 راية المضاعفة ضاعفت خبرتك المكتسبة (2x)!',
            style: const TextStyle(
              color: Colors.cyanAccent,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: customTheme.surfaceElevated.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: customTheme.borderSubtle),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'أنت',
                      style: TextStyle(
                        color: customTheme.textMuted,
                        fontFamily: 'Cairo',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '$myScore',
                      style: TextStyle(
                        color: accent,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 2, height: 45, color: customTheme.borderSubtle),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      opponentName,
                      style: TextStyle(
                        color: customTheme.textMuted,
                        fontFamily: 'Cairo',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      '$opponentScore',
                      style: const TextStyle(
                        color: Color(0xFFF87171),
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (rematchState == RematchUIState.receivedOffer) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.flash_on,
                  color: accent,
                  size: 20,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'الخصم يطلب إعادة النزال! (${countdown}s)',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      fontFamily: 'Cairo',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (rematchState == RematchUIState.opponentLeft) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white24),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.door_back_door_outlined,
                  color: Colors.white60,
                  size: 18,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'غادر الخصم شاشة النزال أو انتهى الوقت',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
