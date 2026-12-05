import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_payload_models.dart';
import 'puzzle_contracts.dart';

/// Rapid True/False Swipe Card («صح أم خطأ بالسحب السريع»).
/// Supports horizontal swipe right (`صحيحة`) / left (`خاطئة`) AND direct
/// accessible buttons underneath for 1-tap play. Respects `disableAnimationsOf`.
class TrueFalseSwipeCard extends StatefulWidget {
  final TrueFalseSwipePayload payload;
  final bool isLocked;
  final PuzzleCompletedCallback onCompleted;

  const TrueFalseSwipeCard({
    super.key,
    required this.payload,
    required this.onCompleted,
    this.isLocked = false,
  });

  @override
  State<TrueFalseSwipeCard> createState() => _TrueFalseSwipeCardState();
}

class _TrueFalseSwipeCardState extends State<TrueFalseSwipeCard> {
  double _dragDx = 0;
  bool? _answeredChoice;

  @override
  void didUpdateWidget(covariant TrueFalseSwipeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload.statement != widget.payload.statement) {
      _dragDx = 0;
      _answeredChoice = null;
    }
  }

  void _submitChoice(bool chosenTrue) {
    if (_answeredChoice != null || widget.isLocked) return;
    final isCorrect = chosenTrue == widget.payload.isTrue;
    unawaited(HapticService.instance.tap());
    setState(() {
      _answeredChoice = chosenTrue;
      _dragDx = 0;
    });
    widget.onCompleted(
      PuzzleOutcome(
        isCorrect: isCorrect,
        summaryNote: widget.payload.correctionNote.isNotEmpty
            ? widget.payload.correctionNote
            : (widget.payload.isTrue
                ? 'المعلومة صحيحة ✅'
                : 'المعلومة خاطئة ❌'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final isDone = _answeredChoice != null || widget.isLocked;
    final isSwipingTrue = _dragDx > 24;
    final isSwipingFalse = _dragDx < -24;

    Color cardBorder = theme.sovereignAccent.withValues(alpha: 0.65);
    Color cardBg = theme.surfaceCard.withValues(alpha: 0.94);
    if (_answeredChoice != null) {
      final correct = _answeredChoice == widget.payload.isTrue;
      cardBorder = correct ? const Color(0xFF4ADE80) : const Color(0xFFF87171);
      cardBg = correct ? const Color(0xFF14532D) : const Color(0xFF7F1D1D);
    } else if (isSwipingTrue) {
      cardBorder = const Color(0xFF4ADE80);
    } else if (isSwipingFalse) {
      cardBorder = const Color(0xFFF87171);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          key: const ValueKey('true_false_swipe_area'),
          onHorizontalDragUpdate: isDone
              ? null
              : (d) => setState(() {
                    _dragDx = (_dragDx + d.delta.dx).clamp(-120.0, 120.0);
                  }),
          onHorizontalDragEnd: isDone
              ? null
              : (_) {
                  if (_dragDx > 52) {
                    _submitChoice(true);
                  } else if (_dragDx < -52) {
                    _submitChoice(false);
                  } else {
                    setState(() => _dragDx = 0);
                  }
                },
          child: Transform.translate(
            offset: Offset(disableAnim ? 0 : _dragDx * 0.45, 0),
            child: Transform.rotate(
              angle: disableAnim ? 0 : (_dragDx / 900.0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cardBorder, width: 1.8),
                ),
                child: Column(
                  children: [
                    Text(
                      isSwipingTrue
                          ? '✅ معلومة صحيحة'
                          : isSwipingFalse
                              ? '❌ معلومة خاطئة'
                              : 'اسحب يميناً (صح) أو يساراً (خطأ) أو اختر بالأسفل',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: isSwipingTrue
                            ? const Color(0xFF4ADE80)
                            : isSwipingFalse
                                ? const Color(0xFFF87171)
                                : theme.sovereignAccent,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.payload.statement,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1.55,
                        color: Color(0xFFFFF8E1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  key: const ValueKey('true_false_btn_true'),
                  onPressed: isDone ? null : () => _submitChoice(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF15803D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_rounded, size: 19),
                  label: const Text(
                    'معلومة صحيحة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  key: const ValueKey('true_false_btn_false'),
                  onPressed: isDone ? null : () => _submitChoice(false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB91C1C),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.cancel_rounded, size: 19),
                  label: const Text(
                    'معلومة خاطئة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
