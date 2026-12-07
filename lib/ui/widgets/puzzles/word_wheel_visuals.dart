import 'package:flutter/material.dart';

import '../../../core/theme/app_custom_theme.dart';

/// CustomPainter for the circular glowing trail inside [WordWheelCanvas].
class WordWheelTrailPainter extends CustomPainter {
  final List<Offset> centers;
  final List<int> selectedIndices;
  final Offset? activeDragPoint;
  final Color accentColor;
  final Color surfaceColor;

  const WordWheelTrailPainter({
    required this.centers,
    required this.selectedIndices,
    required this.activeDragPoint,
    required this.accentColor,
    required this.surfaceColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final bgPaint = Paint()
      ..color = surfaceColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(center, size.width / 2 - 4, bgPaint);
    canvas.drawCircle(center, size.width / 2 - 4, ringPaint);

    if (selectedIndices.isEmpty) return;

    final linePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(
        centers[selectedIndices.first].dx,
        centers[selectedIndices.first].dy,
      );
    for (var i = 1; i < selectedIndices.length; i++) {
      final pt = centers[selectedIndices[i]];
      path.lineTo(pt.dx, pt.dy);
    }
    if (activeDragPoint != null) {
      path.lineTo(activeDragPoint!.dx, activeDragPoint!.dy);
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant WordWheelTrailPainter oldDelegate) => true;
}

/// Renders the RTL answer letter slots above the WordWheel.
class WordWheelAnswerSlots extends StatelessWidget {
  final List<String> targetLetters;
  final List<String> wheelLetters;
  final List<int> selectedIndices;
  final Set<int> revealedSlotIndices;
  final bool solved;
  final bool wrongFlash;

  const WordWheelAnswerSlots({
    super.key,
    required this.targetLetters,
    required this.wheelLetters,
    required this.selectedIndices,
    required this.revealedSlotIndices,
    required this.solved,
    required this.wrongFlash,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: List.generate(targetLetters.length, (slotIdx) {
        String displayChar = '';
        if (solved) {
          displayChar = targetLetters[slotIdx];
        } else if (slotIdx < selectedIndices.length) {
          displayChar = wheelLetters[selectedIndices[slotIdx]];
        } else if (revealedSlotIndices.contains(slotIdx)) {
          displayChar = targetLetters[slotIdx];
        }
        final isHintedOnly = !solved &&
            slotIdx >= selectedIndices.length &&
            revealedSlotIndices.contains(slotIdx);

        Color borderColor = theme.sovereignAccent.withValues(alpha: 0.45);
        Color bgColor = theme.surfaceCard.withValues(alpha: 0.9);
        if (solved) {
          borderColor = const Color(0xFF4ADE80);
          bgColor = const Color(0xFF14532D);
        } else if (wrongFlash) {
          borderColor = const Color(0xFFF87171);
          bgColor = const Color(0xFF7F1D1D);
        } else if (displayChar.isNotEmpty) {
          borderColor = theme.sovereignAccent;
        }

        return Container(
          key: ValueKey('word_wheel_slot_$slotIdx'),
          width: 40,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderColor, width: 1.6),
          ),
          child: Text(
            displayChar,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: isHintedOnly
                  ? theme.sovereignAccent.withValues(alpha: 0.72)
                  : const Color(0xFFFFF8E1),
            ),
          ),
        );
      }),
    );
  }
}

/// Prominent live connected Arabic preview bar rendered while dragging/tapping
/// letters on [WordWheelCanvas] (falls back cleanly to status message when idle).
class WordWheelLivePreviewPill extends StatelessWidget {
  final String activeWord;
  final String? statusMessage;
  final bool solved;
  final bool wrongFlash;

  const WordWheelLivePreviewPill({
    super.key,
    required this.activeWord,
    required this.statusMessage,
    required this.solved,
    required this.wrongFlash,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final showWordPill = activeWord.isNotEmpty && !solved;
    if (showWordPill) {
      return Container(
        key: const ValueKey('word_wheel_live_preview'),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
        decoration: BoxDecoration(
          color: wrongFlash
              ? const Color(0xFF7F1D1D)
              : theme.sovereignAccent.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: wrongFlash
                ? const Color(0xFFF87171)
                : theme.sovereignAccent,
            width: 1.5,
          ),
        ),
        child: Text(
          activeWord,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: wrongFlash
                ? const Color(0xFFFCA5A5)
                : theme.sovereignAccent,
          ),
        ),
      );
    }

    if (statusMessage == null) return const SizedBox(height: 22);
    return Text(
      statusMessage!,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: solved
            ? const Color(0xFF4ADE80)
            : wrongFlash
                ? const Color(0xFFFCA5A5)
                : theme.textMuted,
      ),
    );
  }
}
