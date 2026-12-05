import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/arabic_puzzle_normalizer.dart';
import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_payload_models.dart';
import 'puzzle_contracts.dart';
import 'puzzle_hint_bar.dart';
import 'word_wheel_visuals.dart';

/// Interactive circular Arabic letter-connection wheel («عجلة كلمات كراش»).
///
/// Supports BOTH smooth finger drag-to-connect across letters AND tap-to-select
/// for accessibility & deterministic testing. Wraps the custom wheel trail in
/// [RepaintBoundary] and adapts 100% to [AppCustomTheme].
class WordWheelCanvas extends StatefulWidget {
  final WordWheelPayload payload;
  final bool isLocked;
  final PuzzleCompletedCallback onCompleted;
  final PuzzleHintPurchaser? onPurchaseHint;
  final int hintCost;

  const WordWheelCanvas({
    super.key,
    required this.payload,
    required this.onCompleted,
    this.isLocked = false,
    this.onPurchaseHint,
    this.hintCost = 15,
  });

  @override
  State<WordWheelCanvas> createState() => _WordWheelCanvasState();
}

class _WordWheelCanvasState extends State<WordWheelCanvas> {
  static const double _wheelSize = 224;
  static const double _orbitRadius = 74;
  static const double _nodeRadius = 24;

  late List<String> _wheelLetters;
  late List<String> _targetLetters;
  final List<int> _selectedIndices = [];
  final Set<int> _revealedSlotIndices = {};
  final Set<String> _foundBonusWords = {};

  Offset? _activeDragPoint;
  bool _solved = false;
  bool _wrongFlash = false;
  int _hintsUsed = 0;
  String? _statusMessage;
  Timer? _resetTimer;

  @override
  void initState() {
    super.initState();
    _initPayload();
  }

  @override
  void didUpdateWidget(covariant WordWheelCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload.targetWord != widget.payload.targetWord ||
        oldWidget.payload.wheelLetters.join() !=
            widget.payload.wheelLetters.join()) {
      _resetTimer?.cancel();
      _initPayload();
    }
  }

  void _initPayload() {
    _wheelLetters = List<String>.from(widget.payload.wheelLetters);
    _targetLetters = ArabicPuzzleNormalizer.splitLetters(
      widget.payload.targetWord,
    );
    _selectedIndices.clear();
    _revealedSlotIndices.clear();
    _foundBonusWords.clear();
    _activeDragPoint = null;
    _solved = false;
    _wrongFlash = false;
    _hintsUsed = 0;
    _statusMessage = 'اسحب أو انقر الحروف لتكوين الإجابة';
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _resetTimer = null;
    super.dispose();
  }

  List<Offset> _computeNodeCenters() {
    const center = Offset(_wheelSize / 2, _wheelSize / 2);
    final count = _wheelLetters.length;
    return List.generate(count, (i) {
      final angle = (2 * math.pi * i / count) - (math.pi / 2);
      return Offset(
        center.dx + _orbitRadius * math.cos(angle),
        center.dy + _orbitRadius * math.sin(angle),
      );
    });
  }

  int? _hitTestNode(Offset localPos, List<Offset> centers) {
    for (var i = 0; i < centers.length; i++) {
      if ((localPos - centers[i]).distance <= _nodeRadius + 6) {
        return i;
      }
    }
    return null;
  }

  void _selectIndex(int index) {
    if (_solved || widget.isLocked) return;
    if (_selectedIndices.contains(index)) {
      // Allow backtracking one step when dragging back over previous letter
      if (_selectedIndices.length >= 2 &&
          _selectedIndices[_selectedIndices.length - 2] == index) {
        setState(() => _selectedIndices.removeLast());
        unawaited(HapticService.instance.tap());
      }
      return;
    }
    if (_selectedIndices.length >= _wheelLetters.length) return;
    setState(() {
      _wrongFlash = false;
      _selectedIndices.add(index);
      _statusMessage = _selectedIndices.map((i) => _wheelLetters[i]).join();
    });
    unawaited(HapticService.instance.tap());
    unawaited(SoundService().playClick());
  }

  void _evaluateAttempt({bool fromTap = false}) {
    if (_solved || widget.isLocked || _selectedIndices.isEmpty) return;
    final attempt = _selectedIndices.map((i) => _wheelLetters[i]).join();

    if (ArabicPuzzleNormalizer.matchesAny(
      attempt,
      widget.payload.effectiveAcceptedAnswers,
    )) {
      _resetTimer?.cancel();
      setState(() {
        _solved = true;
        _wrongFlash = false;
        _activeDragPoint = null;
        _statusMessage = 'أحسنت! الإجابة الصحيحة: ${widget.payload.targetWord}';
      });
      widget.onCompleted(
        PuzzleOutcome(
          isCorrect: true,
          hintsUsed: _hintsUsed,
          bonusWordsFound: _foundBonusWords.length,
          summaryNote: widget.payload.targetWord,
        ),
      );
      return;
    }

    // Check bonus words (on drag release, or on tap only if NOT a prefix of targetWord!)
    final normAttempt = ArabicPuzzleNormalizer.normalizeForMatch(attempt);
    final isPrefixOfTarget = widget.payload.effectiveAcceptedAnswers.any(
      (ans) => ArabicPuzzleNormalizer.normalizeForMatch(ans)
          .startsWith(normAttempt),
    );
    if ((!fromTap || !isPrefixOfTarget) &&
        widget.payload.bonusWords.isNotEmpty &&
        ArabicPuzzleNormalizer.matchesAny(attempt, widget.payload.bonusWords)) {
      final isNew = _foundBonusWords.add(normAttempt);
      setState(() {
        _activeDragPoint = null;
        _selectedIndices.clear();
        _statusMessage = isNew
            ? '✨ كلمة إضافية رائعة: «$attempt»! واصل للوصول للإجابة'
            : 'سبق العثور على الكلمة الإضافية «$attempt»';
      });
      unawaited(HapticService.instance.correct());
      return;
    }

    // In tap mode, only auto-reject when target length is reached
    if (fromTap && _selectedIndices.length < _targetLetters.length) {
      return;
    }

    setState(() {
      _wrongFlash = true;
      _activeDragPoint = null;
      _statusMessage = '«$attempt» ليست المطلوبة — حاول مرة أخرى';
    });
    unawaited(HapticService.instance.wrong());
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted || _solved) return;
      setState(() {
        _wrongFlash = false;
        _selectedIndices.clear();
      });
    });
  }

  Future<void> _useRevealLetterHint() async {
    if (_solved || widget.isLocked) return;
    int? slotToReveal;
    for (final idx in widget.payload.hintLetterIndices) {
      if (idx >= 0 &&
          idx < _targetLetters.length &&
          !_revealedSlotIndices.contains(idx)) {
        slotToReveal = idx;
        break;
      }
    }
    slotToReveal ??= List.generate(_targetLetters.length, (i) => i)
        .cast<int?>()
        .firstWhere(
          (i) => i != null && !_revealedSlotIndices.contains(i),
          orElse: () => null,
        );
    if (slotToReveal == null) return;

    final purchaser = widget.onPurchaseHint ?? defaultPuzzleHintPurchaser;
    final ok = await purchaser(widget.hintCost, 'word_wheel_reveal_letter');
    if (!mounted) return;
    if (!ok) {
      setState(() => _statusMessage = 'رصيد الدنانير غير كافٍ للتلميح 🪙');
      return;
    }
    unawaited(HapticService.instance.tap());
    setState(() {
      _hintsUsed++;
      _revealedSlotIndices.add(slotToReveal!);
      _statusMessage =
          'تم كشف الحرف رقم ${slotToReveal + 1}: «${_targetLetters[slotToReveal]}»';
    });
  }

  void _shuffleWheel() {
    if (_solved || widget.isLocked) return;
    unawaited(HapticService.instance.tap());
    setState(() {
      _selectedIndices.clear();
      _activeDragPoint = null;
      _wheelLetters = List<String>.from(_wheelLetters)..shuffle();
    });
  }

  void _clearSelection() {
    if (_solved || widget.isLocked) return;
    _resetTimer?.cancel();
    setState(() {
      _selectedIndices.clear();
      _activeDragPoint = null;
      _wrongFlash = false;
      _statusMessage = 'اسحب أو انقر الحروف لتكوين الإجابة';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final centers = _computeNodeCenters();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WordWheelAnswerSlots(
          targetLetters: _targetLetters,
          wheelLetters: _wheelLetters,
          selectedIndices: _selectedIndices,
          revealedSlotIndices: _revealedSlotIndices,
          solved: _solved,
          wrongFlash: _wrongFlash,
        ),
        const SizedBox(height: 8),
        if (_statusMessage != null)
          Text(
            _statusMessage!,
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
        const SizedBox(height: 10),
        Center(
          child: GestureDetector(
            onPanStart: (d) {
              final hit = _hitTestNode(d.localPosition, centers);
              if (hit != null) {
                _selectIndex(hit);
                setState(() => _activeDragPoint = d.localPosition);
              }
            },
            onPanUpdate: (d) {
              if (_solved || widget.isLocked || _selectedIndices.isEmpty) return;
              final hit = _hitTestNode(d.localPosition, centers);
              if (hit != null) _selectIndex(hit);
              setState(() => _activeDragPoint = d.localPosition);
            },
            onPanEnd: (_) => _evaluateAttempt(fromTap: false),
            child: SizedBox(
              width: _wheelSize,
              height: _wheelSize,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: WordWheelTrailPainter(
                          centers: centers,
                          selectedIndices: _selectedIndices,
                          activeDragPoint: _activeDragPoint,
                          accentColor: theme.sovereignAccent,
                          surfaceColor: theme.surfaceCard,
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < _wheelLetters.length; i++)
                    Positioned(
                      left: centers[i].dx - _nodeRadius,
                      top: centers[i].dy - _nodeRadius,
                      child: GestureDetector(
                        key: ValueKey('word_wheel_node_$i'),
                        onTap: () {
                          _selectIndex(i);
                          _evaluateAttempt(fromTap: true);
                        },
                        child: Container(
                          width: _nodeRadius * 2,
                          height: _nodeRadius * 2,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _selectedIndices.contains(i)
                                ? theme.sovereignAccent
                                : theme.deepBackground,
                            border: Border.all(
                              color: theme.sovereignAccent,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 6,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Text(
                            _wheelLetters[i],
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: _selectedIndices.contains(i)
                                  ? theme.onAccent
                                  : const Color(0xFFFFF8E1),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        PuzzleHintBar(
          primaryHintLabel: 'كشف حرف',
          primaryHintCost: widget.hintCost,
          onPrimaryHint: (_solved || widget.isLocked) ? null : _useRevealLetterHint,
          secondaryLabel: 'خلط',
          secondaryIcon: Icons.shuffle_rounded,
          onSecondary: (_solved || widget.isLocked) ? null : _shuffleWheel,
          onClear: (_solved || widget.isLocked) ? null : _clearSelection,
        ),
      ],
    );
  }
}
