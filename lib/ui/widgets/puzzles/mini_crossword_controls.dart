import 'package:flutter/material.dart';

import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_payload_models.dart';

/// Active clue switcher banner & in-app Arabic letter bank for [MiniCrosswordGrid].
class MiniCrosswordClueHeader extends StatelessWidget {
  final MiniCrosswordEntry entry;
  final int activeIndex;
  final int totalEntries;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const MiniCrosswordClueHeader({
    super.key,
    required this.entry,
    required this.activeIndex,
    required this.totalEntries,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.sovereignAccent.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrev,
            icon: Icon(
              Icons.chevron_right_rounded,
              color: theme.sovereignAccent,
            ),
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  '${entry.isAcross ? 'أفقي' : 'عمودي'} (${activeIndex + 1}/$totalEntries)',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: theme.sovereignAccent,
                  ),
                ),
                Text(
                  entry.clue,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFFFF8E1),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: Icon(
              Icons.chevron_left_rounded,
              color: theme.sovereignAccent,
            ),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class MiniCrosswordLetterBank extends StatelessWidget {
  final List<String> letters;
  final bool disabled;
  final ValueChanged<String> onTapLetter;

  const MiniCrosswordLetterBank({
    super.key,
    required this.letters,
    required this.disabled,
    required this.onTapLetter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: List.generate(letters.length, (i) {
        final letter = letters[i];
        return InkWell(
          key: ValueKey('crossword_key_$i'),
          onTap: disabled ? null : () => onTapLetter(letter),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 38,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.surfaceCard.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.sovereignAccent.withValues(alpha: 0.55),
              ),
            ),
            child: Text(
              letter,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFF8E1),
              ),
            ),
          ),
        );
      }),
    );
  }
}
