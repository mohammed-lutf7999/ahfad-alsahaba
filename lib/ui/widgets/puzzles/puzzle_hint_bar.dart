import 'package:flutter/material.dart';

import '../../../core/theme/app_custom_theme.dart';

/// Compact RTL action & hint bar shared across Plan 22 interactive puzzle widgets.
/// Uses explicit vertical padding (`8px`) inside bounded buttons so Arabic `Cairo`
/// labels never clip vertically on `360dp` screens (`AGENTS.md` Rule #6).
class PuzzleHintBar extends StatelessWidget {
  final String primaryHintLabel;
  final int primaryHintCost;
  final VoidCallback? onPrimaryHint;
  final String? secondaryLabel;
  final IconData? secondaryIcon;
  final VoidCallback? onSecondary;
  final VoidCallback? onClear;
  final Key? primaryHintKey;
  final Key? secondaryKey;
  final Key? clearKey;

  const PuzzleHintBar({
    super.key,
    required this.primaryHintLabel,
    required this.primaryHintCost,
    required this.onPrimaryHint,
    this.secondaryLabel,
    this.secondaryIcon,
    this.onSecondary,
    this.onClear,
    this.primaryHintKey,
    this.secondaryKey,
    this.clearKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              key: primaryHintKey ?? const ValueKey('puzzle_primary_hint_btn'),
              onPressed: onPrimaryHint,
              style: OutlinedButton.styleFrom(
                backgroundColor: theme.surfaceCard.withValues(alpha: 0.9),
                foregroundColor: theme.sovereignAccent,
                side: BorderSide(
                  color: theme.sovereignAccent.withValues(alpha: 0.65),
                  width: 1.2,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(
                Icons.lightbulb_outline_rounded,
                size: 16,
                color: theme.sovereignAccent,
              ),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  primaryHintCost > 0
                      ? '$primaryHintLabel ($primaryHintCost)'
                      : primaryHintLabel,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (secondaryLabel != null && onSecondary != null) ...[
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                key: secondaryKey ?? const ValueKey('puzzle_secondary_btn'),
                onPressed: onSecondary,
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.surfaceCard.withValues(alpha: 0.72),
                  foregroundColor: const Color(0xFFFFF8E1),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(secondaryIcon ?? Icons.shuffle_rounded, size: 15),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    secondaryLabel!,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        if (onClear != null) ...[
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                key: clearKey ?? const ValueKey('puzzle_clear_btn'),
                onPressed: onClear,
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.surfaceCard.withValues(alpha: 0.72),
                  foregroundColor: const Color(0xFFFFF8E1),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.backspace_outlined, size: 15),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'مسح',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
