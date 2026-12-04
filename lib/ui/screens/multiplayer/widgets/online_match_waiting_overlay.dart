import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';

/// Royal opaque overlay shown when the local player finishes all questions first
/// in a live human online battle and waits for the opponent to finish (or safety timeout).
class OnlineMatchWaitingOverlay extends StatelessWidget {
  const OnlineMatchWaitingOverlay({
    super.key,
    required this.myScore,
    required this.opponentName,
    required this.opponentScore,
    required this.opponentQuestionIndex,
    required this.totalQuestions,
    required this.secondsRemaining,
  });

  final int myScore;
  final String opponentName;
  final int opponentScore;
  final int opponentQuestionIndex;
  final int totalQuestions;
  final int secondsRemaining;

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final clampedOppQ = opponentQuestionIndex.clamp(0, totalQuestions);
    final displayOppQ = clampedOppQ < totalQuestions ? clampedOppQ + 1 : totalQuestions;

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.78),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Container(
            key: const Key('online_match_waiting_overlay'),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              color: customTheme.surfaceCard.withValues(alpha: 1.0),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: accent.withValues(alpha: 0.65),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 52,
                  height: 52,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.5,
                    color: accent,
                    backgroundColor: accent.withValues(alpha: 0.16),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'أحسنت! أنهيت أسئلتك بنجاح 🎯',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: customTheme.textLight,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'بانتظار إكمال $opponentName لأسئلته لحسم النتيجة العادلة...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: customTheme.textMuted,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'نقاطك النهائية',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                color: customTheme.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$myScore',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                color: accent,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 38, color: Colors.white12),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'تقدّم الخصم ($displayOppQ / $totalQuestions)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                color: customTheme.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$opponentScore',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.shield_outlined, size: 16, color: accent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'حسم تلقائي عادل خلال $secondsRemaining ثانية',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            color: accent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
