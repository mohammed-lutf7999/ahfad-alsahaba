import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_payload_models.dart';
import 'puzzle_contracts.dart';
import 'puzzle_hint_bar.dart';

/// Duolingo-style Arabic verse / hadith / salaf-quote segment ordering puzzle.
/// Deterministically shuffles segments (guaranteed out of original order) and
/// validates exact sequence upon assembly.
class VerseSequenceBuilder extends StatefulWidget {
  final SequenceOrderPayload payload;
  final bool isLocked;
  final PuzzleCompletedCallback onCompleted;
  final PuzzleHintPurchaser? onPurchaseHint;
  final int hintCost;

  const VerseSequenceBuilder({
    super.key,
    required this.payload,
    required this.onCompleted,
    this.isLocked = false,
    this.onPurchaseHint,
    this.hintCost = 20,
  });

  @override
  State<VerseSequenceBuilder> createState() => _VerseSequenceBuilderState();
}

class _VerseSequenceBuilderState extends State<VerseSequenceBuilder> {
  late List<int> _bankOrder;
  final List<int> _assembledOrder = [];
  bool _solved = false;
  bool _wrongFlash = false;
  int _hintsUsed = 0;
  String? _notice;
  Timer? _resetTimer;

  @override
  void initState() {
    super.initState();
    _initPuzzle();
  }

  @override
  void didUpdateWidget(covariant VerseSequenceBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload.segments.join('|') !=
        widget.payload.segments.join('|')) {
      _resetTimer?.cancel();
      _initPuzzle();
    }
  }

  void _initPuzzle() {
    final n = widget.payload.segments.length;
    // Deterministic non-trivial shuffle so tests and gameplay are predictable & fair
    _bankOrder = List.generate(n, (i) => (i * 2 + 1) % n);
    if (_bankOrder.toSet().length != n) {
      _bankOrder = List.generate(n, (i) => n - 1 - i);
    }
    _assembledOrder.clear();
    _solved = false;
    _wrongFlash = false;
    _hintsUsed = 0;
    _notice = 'انقر على المقاطع بالترتيب الصحيح لإتمام النص';
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _resetTimer = null;
    super.dispose();
  }

  void _pickSegment(int originalIndex) {
    if (_solved ||
        widget.isLocked ||
        _assembledOrder.contains(originalIndex)) {
      return;
    }
    unawaited(HapticService.instance.tap());
    unawaited(SoundService().playClick());
    setState(() {
      _wrongFlash = false;
      _assembledOrder.add(originalIndex);
      _notice = null;
    });
    if (_assembledOrder.length == widget.payload.segments.length) {
      _validateSequence();
    }
  }

  void _removeAssembledAt(int position) {
    if (_solved || widget.isLocked) return;
    unawaited(HapticService.instance.tap());
    setState(() {
      _wrongFlash = false;
      _assembledOrder.removeAt(position);
    });
  }

  void _validateSequence() {
    var allMatch = true;
    for (var i = 0; i < _assembledOrder.length; i++) {
      if (_assembledOrder[i] != i) {
        allMatch = false;
        break;
      }
    }
    if (allMatch) {
      _resetTimer?.cancel();
      setState(() {
        _solved = true;
        _wrongFlash = false;
        _notice = widget.payload.reference.isNotEmpty
            ? 'أحسنت! (${widget.payload.reference}) ✅'
            : 'أحسنت! الترتيب صحيح بالكامل ✅';
      });
      widget.onCompleted(
        PuzzleOutcome(
          isCorrect: true,
          hintsUsed: _hintsUsed,
          summaryNote: widget.payload.segments.join(' '),
        ),
      );
      return;
    }

    setState(() {
      _wrongFlash = true;
      _notice = 'الترتيب غير دقيق — أعد المحاولة';
    });
    unawaited(HapticService.instance.wrong());
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted || _solved) return;
      setState(() {
        _wrongFlash = false;
        _assembledOrder.clear();
      });
    });
  }

  Future<void> _usePinNextSegmentHint() async {
    if (_solved || widget.isLocked) return;
    // Keep any leading correct prefix, then append the exact next expected segment
    var validPrefix = 0;
    while (validPrefix < _assembledOrder.length &&
        _assembledOrder[validPrefix] == validPrefix) {
      validPrefix++;
    }
    if (validPrefix >= widget.payload.segments.length) return;

    final purchaser = widget.onPurchaseHint ?? defaultPuzzleHintPurchaser;
    final ok = await purchaser(widget.hintCost, 'sequence_pin_next');
    if (!mounted) return;
    if (!ok) {
      setState(() => _notice = 'رصيد الدنانير غير كافٍ للتلميح 🪙');
      return;
    }
    unawaited(HapticService.instance.tap());
    setState(() {
      _hintsUsed++;
      _assembledOrder
        ..removeRange(validPrefix, _assembledOrder.length)
        ..add(validPrefix);
      _wrongFlash = false;
    });
    if (_assembledOrder.length == widget.payload.segments.length) {
      _validateSequence();
    }
  }

  void _clearAll() {
    if (_solved || widget.isLocked) return;
    _resetTimer?.cancel();
    setState(() {
      _wrongFlash = false;
      _assembledOrder.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Assembled passage box
        Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _solved
                ? const Color(0xFF14532D)
                : _wrongFlash
                    ? const Color(0xFF7F1D1D)
                    : theme.surfaceCard.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _solved
                  ? const Color(0xFF4ADE80)
                  : _wrongFlash
                      ? const Color(0xFFF87171)
                      : theme.sovereignAccent.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: _assembledOrder.isEmpty
              ? Center(
                  child: Text(
                    'ستظهر المقاطع المرتّبة هنا...',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      color: theme.textMuted,
                    ),
                  ),
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(_assembledOrder.length, (pos) {
                    final origIdx = _assembledOrder[pos];
                    return GestureDetector(
                      key: ValueKey('seq_placed_$pos'),
                      onTap: () => _removeAssembledAt(pos),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: theme.sovereignAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: theme.sovereignAccent),
                        ),
                        child: Text(
                          widget.payload.segments[origIdx],
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFFF8E1),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
        ),
        if (_notice != null) ...[
          const SizedBox(height: 8),
          Text(
            _notice!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _solved
                  ? const Color(0xFF4ADE80)
                  : _wrongFlash
                      ? const Color(0xFFFCA5A5)
                      : theme.textMuted,
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Shuffled bank chips
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: _bankOrder.map((origIdx) {
            final used = _assembledOrder.contains(origIdx);
            return Opacity(
              opacity: used ? 0.3 : 1.0,
              child: InkWell(
                key: ValueKey('seq_chip_$origIdx'),
                onTap: (used || _solved || widget.isLocked)
                    ? null
                    : () => _pickSegment(origIdx),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: theme.deepBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.sovereignAccent.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Text(
                    widget.payload.segments[origIdx],
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: theme.sovereignAccent,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        PuzzleHintBar(
          primaryHintLabel: 'تثبيت المقطع التالي',
          primaryHintCost: widget.hintCost,
          onPrimaryHint:
              (_solved || widget.isLocked) ? null : _usePinNextSegmentHint,
          onClear: (_solved || widget.isLocked) ? null : _clearAll,
        ),
      ],
    );
  }
}
