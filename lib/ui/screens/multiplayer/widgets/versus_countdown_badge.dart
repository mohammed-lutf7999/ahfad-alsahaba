import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/services/app_control_service.dart';
import '../../chat/widgets/quick_phrases_bar.dart';

/// Dedicated central VS + countdown + quick-phrases band between the two player halves.
class VersusCountdownBadge extends StatelessWidget {
  const VersusCountdownBadge({
    super.key,
    required this.vsScale,
    required this.bothReady,
    required this.waitingForOpponent,
    required this.countdown,
    required this.isFriendly,
    required this.opponentName,
    required this.activeQuickPhrase,
    required this.phraseIsMine,
    required this.onQuickPhraseSelected,
  });

  final Animation<double> vsScale;
  final bool bothReady;
  final bool waitingForOpponent;
  final int countdown;
  final bool isFriendly;
  final String opponentName;
  final String? activeQuickPhrase;
  final bool phraseIsMine;
  final void Function(String phrase) onQuickPhraseSelected;

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final quickPhrasesEnabled =
        AppControlService.instance.featureFlagsNotifier.value.quickPhrases;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.45),
        border: Border.symmetric(
          horizontal: BorderSide(color: customTheme.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: vsScale,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: customTheme.buttonGradient,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 15,
                      ),
                    ],
                  ),
                  child: Text(
                    'VS',
                    style: TextStyle(
                      color: customTheme.onAccent,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              if (bothReady)
                Text(
                  '$countdown',
                  style: TextStyle(
                    color: accent,
                    fontSize: 44,
                    fontWeight: FontWeight.bold,
                    shadows: const [Shadow(color: Colors.black, blurRadius: 10)],
                  ),
                )
              else if (waitingForOpponent)
                Flexible(
                  child: Text(
                    'في انتظار تأكيد الخصم...',
                    style: TextStyle(
                      color: customTheme.textMuted,
                      fontSize: 16,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
            ],
          ),
          if (activeQuickPhrase != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: phraseIsMine
                    ? accent.withValues(alpha: 0.18)
                    : customTheme.surfaceCard.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: accent.withValues(alpha: 0.65),
                ),
              ),
              child: Text(
                phraseIsMine
                    ? 'أنت: $activeQuickPhrase'
                    : '$opponentName: $activeQuickPhrase',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          if (quickPhrasesEnabled) ...[
            const SizedBox(height: 8),
            QuickPhrasesBar(
              compact: true,
              onPhraseSelected: onQuickPhraseSelected,
            ),
          ],
          if (isFriendly) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.tealAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.tealAccent.withValues(alpha: 0.5),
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
        ],
      ),
    );
  }
}
