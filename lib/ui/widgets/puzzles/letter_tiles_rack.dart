import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/arabic_puzzle_normalizer.dart';
import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_payload_models.dart';
import 'puzzle_contracts.dart';
import 'puzzle_hint_bar.dart';

/// Scrambled Arabic letter-tiles assembler («تركيب الحروف المبعثرة»).
/// Zero system keyboard; tap tiles to fill slots, tap a filled slot to return it.
class LetterTilesRack extends StatefulWidget {
  final LetterTilesPayload payload;
  final bool isLocked;
  final PuzzleCompletedCallback onCompleted;
  final PuzzleHintPurchaser? onPurchaseHint;
  final int hintCost;

  const LetterTilesRack({
    super.key,
    required this.payload,
    required this.onCompleted,
    this.isLocked = false,
    this.onPurchaseHint,
    this.hintCost = 15,
  });

  @override
  State<LetterTilesRack> createState() => _LetterTilesRackState();
}

class _LetterTilesRackState extends State<LetterTilesRack> {
  late List<String> _targetLetters;
  late List<String> _tiles;
  late List<int?> _placedTileIndices;
  final Set<int> _removedDecoyIndices = {};

  bool _solved = false;
  bool _wrongFlash = false;
  int _hintsUsed = 0;
  String? _notice;
  Timer? _wrongResetTimer;

  @override
  void initState() {
    super.initState();
    _initPuzzle();
  }

  @override
  void didUpdateWidget(covariant LetterTilesRack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload.targetWord != widget.payload.targetWord ||
        oldWidget.payload.tiles.join() != widget.payload.tiles.join()) {
      _wrongResetTimer?.cancel();
      _initPuzzle();
    }
  }

  void _initPuzzle() {
    _targetLetters =
        ArabicPuzzleNormalizer.splitLetters(widget.payload.targetWord);
    _tiles = List<String>.from(widget.payload.tiles);
    _placedTileIndices = List<int?>.filled(_targetLetters.length, null);
    _removedDecoyIndices.clear();
    _solved = false;
    _wrongFlash = false;
    _hintsUsed = 0;
    _notice = 'انقر على الحروف بالترتيب لتكوين الإجابة';
  }

  @override
  void dispose() {
    _wrongResetTimer?.cancel();
    _wrongResetTimer = null;
    super.dispose();
  }

  void _tapTile(int tileIdx) {
    if (_solved ||
        widget.isLocked ||
        _removedDecoyIndices.contains(tileIdx) ||
        _placedTileIndices.contains(tileIdx)) {
      return;
    }
    final emptySlot = _placedTileIndices.indexOf(null);
    if (emptySlot == -1) return;

    unawaited(HapticService.instance.tap());
    unawaited(SoundService().playClick());
    setState(() {
      _wrongFlash = false;
      _placedTileIndices[emptySlot] = tileIdx;
      _notice = null;
    });

    if (!_placedTileIndices.contains(null)) {
      _validatePlacedWord();
    }
  }

  void _tapSlot(int slotIdx) {
    if (_solved || widget.isLocked) return;
    if (_placedTileIndices[slotIdx] == null) return;
    unawaited(HapticService.instance.tap());
    setState(() {
      _wrongFlash = false;
      _placedTileIndices[slotIdx] = null;
    });
  }

  void _validatePlacedWord() {
    final attempt = _placedTileIndices.map((i) => _tiles[i!]).join();
    if (ArabicPuzzleNormalizer.matchesAny(
      attempt,
      widget.payload.effectiveAcceptedAnswers,
    )) {
      _wrongResetTimer?.cancel();
      setState(() {
        _solved = true;
        _wrongFlash = false;
        _notice = 'أحسنت! الإجابة: ${widget.payload.targetWord} ✅';
      });
      widget.onCompleted(
        PuzzleOutcome(
          isCorrect: true,
          hintsUsed: _hintsUsed,
          summaryNote: widget.payload.targetWord,
        ),
      );
      return;
    }

    setState(() {
      _wrongFlash = true;
      _notice = 'الترتيب غير صحيح — جرّب تعديل الحروف';
    });
    unawaited(HapticService.instance.wrong());
    _wrongResetTimer?.cancel();
    _wrongResetTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _solved) return;
      setState(() {
        _wrongFlash = false;
        _placedTileIndices = List<int?>.filled(_targetLetters.length, null);
      });
    });
  }

  Future<void> _usePlaceNextCorrectHint() async {
    if (_solved || widget.isLocked) return;
    int? targetSlot;
    for (var s = 0; s < _targetLetters.length; s++) {
      final placed = _placedTileIndices[s];
      final expectedNorm =
          ArabicPuzzleNormalizer.normalizeForMatch(_targetLetters[s]);
      if (placed == null ||
          ArabicPuzzleNormalizer.normalizeForMatch(_tiles[placed]) !=
              expectedNorm) {
        targetSlot = s;
        break;
      }
    }
    if (targetSlot == null) return;

    final expectedNorm =
        ArabicPuzzleNormalizer.normalizeForMatch(_targetLetters[targetSlot]);
    // Find a matching tile index not already pinned in a correctly filled slot
    int? matchingTile;
    for (var i = 0; i < _tiles.length; i++) {
      if (_removedDecoyIndices.contains(i)) continue;
      if (ArabicPuzzleNormalizer.normalizeForMatch(_tiles[i]) != expectedNorm) {
        continue;
      }
      final usedInSlot = _placedTileIndices.indexOf(i);
      if (usedInSlot == -1 || usedInSlot >= targetSlot) {
        matchingTile = i;
        break;
      }
    }
    if (matchingTile == null) return;

    final purchaser = widget.onPurchaseHint ?? defaultPuzzleHintPurchaser;
    final ok = await purchaser(widget.hintCost, 'letter_tiles_hint');
    if (!mounted) return;
    if (!ok) {
      setState(() => _notice = 'رصيد الدنانير غير كافٍ للتلميح 🪙');
      return;
    }
    unawaited(HapticService.instance.tap());
    setState(() {
      _hintsUsed++;
      final oldSlot = _placedTileIndices.indexOf(matchingTile);
      if (oldSlot != -1) _placedTileIndices[oldSlot] = null;
      _placedTileIndices[targetSlot!] = matchingTile;
      _wrongFlash = false;
    });
    if (!_placedTileIndices.contains(null)) {
      _validatePlacedWord();
    }
  }

  void _clearAll() {
    if (_solved || widget.isLocked) return;
    _wrongResetTimer?.cancel();
    setState(() {
      _wrongFlash = false;
      _placedTileIndices = List<int?>.filled(_targetLetters.length, null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: List.generate(_targetLetters.length, (slotIdx) {
            final tileIdx = _placedTileIndices[slotIdx];
            final ch = tileIdx != null ? _tiles[tileIdx] : '';
            final bg = _solved
                ? const Color(0xFF14532D)
                : _wrongFlash
                    ? const Color(0xFF7F1D1D)
                    : theme.surfaceCard.withValues(alpha: 0.92);
            final border = _solved
                ? const Color(0xFF4ADE80)
                : _wrongFlash
                    ? const Color(0xFFF87171)
                    : ch.isNotEmpty
                        ? theme.sovereignAccent
                        : theme.sovereignAccent.withValues(alpha: 0.4);
            return GestureDetector(
              key: ValueKey('letter_slot_$slotIdx'),
              onTap: () => _tapSlot(slotIdx),
              child: Container(
                width: 42,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: border, width: 1.6),
                ),
                child: Text(
                  ch,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFFFF8E1),
                  ),
                ),
              ),
            );
          }),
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
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: List.generate(_tiles.length, (i) {
            final used =
                _placedTileIndices.contains(i) || _removedDecoyIndices.contains(i);
            return Opacity(
              opacity: used ? 0.28 : 1.0,
              child: InkWell(
                key: ValueKey('letter_tile_$i'),
                onTap: (used || _solved || widget.isLocked)
                    ? null
                    : () => _tapTile(i),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 44,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.deepBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.sovereignAccent.withValues(alpha: 0.7),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    _tiles[i],
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: theme.sovereignAccent,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),
        PuzzleHintBar(
          primaryHintLabel: 'تثبيت حرف',
          primaryHintCost: widget.hintCost,
          onPrimaryHint:
              (_solved || widget.isLocked) ? null : _usePlaceNextCorrectHint,
          onClear: (_solved || widget.isLocked) ? null : _clearAll,
        ),
      ],
    );
  }
}
