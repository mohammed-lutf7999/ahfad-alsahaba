import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/arabic_puzzle_normalizer.dart';
import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_payload_models.dart';
import 'mini_crossword_controls.dart';
import 'puzzle_contracts.dart';
import 'puzzle_hint_bar.dart';

/// Compact RTL Mini Crossword (`5x5` / `6x6`) with built-in Arabic letter rack
/// (zero system keyboard, zero Android 15/16 insets friction, 100% theme-aware).
class MiniCrosswordGrid extends StatefulWidget {
  final MiniCrosswordPayload payload;
  final bool isLocked;
  final PuzzleCompletedCallback onCompleted;
  final PuzzleHintPurchaser? onPurchaseHint;
  final int hintCost;

  const MiniCrosswordGrid({
    super.key,
    required this.payload,
    required this.onCompleted,
    this.isLocked = false,
    this.onPurchaseHint,
    this.hintCost = 15,
  });

  @override
  State<MiniCrosswordGrid> createState() => _MiniCrosswordGridState();
}

class _MiniCrosswordGridState extends State<MiniCrosswordGrid> {
  late List<List<String?>> _solvedGrid;
  late List<List<String>> _userGrid;
  late List<String> _letterBank;
  int _activeEntryIndex = 0;
  int _activeRow = 0;
  int _activeCol = 0;
  bool _solved = false;
  int _hintsUsed = 0;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _initPuzzle();
  }

  @override
  void didUpdateWidget(covariant MiniCrosswordGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload.entries.length != widget.payload.entries.length ||
        oldWidget.payload.entries.first.word !=
            widget.payload.entries.first.word) {
      _initPuzzle();
    }
  }

  void _initPuzzle() {
    _solvedGrid = widget.payload.buildSolvedGrid() ??
        List.generate(
          widget.payload.rows,
          (_) => List<String?>.filled(widget.payload.cols, null),
        );
    _userGrid = List.generate(
      widget.payload.rows,
      (_) => List<String>.filled(widget.payload.cols, ''),
    );

    if (widget.payload.letterBank.isNotEmpty) {
      _letterBank = List<String>.from(widget.payload.letterBank);
    } else {
      final unique = <String>{};
      for (final row in _solvedGrid) {
        for (final ch in row) {
          if (ch != null && ch.isNotEmpty) unique.add(ch);
        }
      }
      _letterBank = unique.toList()..sort();
    }

    _activeEntryIndex = 0;
    if (widget.payload.entries.isNotEmpty) {
      _activeRow = widget.payload.entries.first.row;
      _activeCol = widget.payload.entries.first.col;
    }
    _solved = false;
    _hintsUsed = 0;
    _notice = null;
  }

  MiniCrosswordEntry get _activeEntry =>
      widget.payload.entries[_activeEntryIndex];

  bool _isCellInActiveEntry(int r, int c) {
    final e = _activeEntry;
    final len = e.letters.length;
    if (e.isAcross) {
      return r == e.row && c >= e.col && c < e.col + len;
    }
    return c == e.col && r >= e.row && r < e.row + len;
  }

  void _selectCell(int r, int c) {
    if (_solved || widget.isLocked || _solvedGrid[r][c] == null) return;
    unawaited(HapticService.instance.tap());
    // Find an entry containing (r, c), preferring the currently active direction
    var nextEntry = _activeEntryIndex;
    if (!_isCellInActiveEntry(r, c)) {
      for (var i = 0; i < widget.payload.entries.length; i++) {
        final e = widget.payload.entries[i];
        final len = e.letters.length;
        final hits = e.isAcross
            ? (r == e.row && c >= e.col && c < e.col + len)
            : (c == e.col && r >= e.row && r < e.row + len);
        if (hits) {
          nextEntry = i;
          break;
        }
      }
    }
    setState(() {
      _activeEntryIndex = nextEntry;
      _activeRow = r;
      _activeCol = c;
      _notice = null;
    });
  }

  void _cycleEntry(int delta) {
    if (widget.payload.entries.isEmpty) return;
    unawaited(HapticService.instance.tap());
    final next =
        (_activeEntryIndex + delta) % widget.payload.entries.length;
    final wrapped = next < 0 ? next + widget.payload.entries.length : next;
    final e = widget.payload.entries[wrapped];
    setState(() {
      _activeEntryIndex = wrapped;
      _activeRow = e.row;
      _activeCol = e.col;
      _notice = null;
    });
  }

  void _typeLetter(String ch) {
    if (_solved || widget.isLocked) return;
    if (_solvedGrid[_activeRow][_activeCol] == null) return;
    unawaited(HapticService.instance.tap());
    unawaited(SoundService().playClick());
    setState(() {
      _userGrid[_activeRow][_activeCol] = ch;
      _notice = null;
      _advanceCursorInActiveEntry();
    });
    _checkSolved();
  }

  void _advanceCursorInActiveEntry() {
    final e = _activeEntry;
    final len = e.letters.length;
    for (var i = 0; i < len; i++) {
      final r = e.isAcross ? e.row : e.row + i;
      final c = e.isAcross ? e.col + i : e.col;
      if (_userGrid[r][c].isEmpty) {
        _activeRow = r;
        _activeCol = c;
        return;
      }
    }
  }

  void _clearActiveCell() {
    if (_solved || widget.isLocked) return;
    setState(() {
      _userGrid[_activeRow][_activeCol] = '';
    });
  }

  Future<void> _revealActiveCellHint() async {
    if (_solved || widget.isLocked) return;
    int? targetR;
    int? targetC;
    if (_solvedGrid[_activeRow][_activeCol] != null &&
        ArabicPuzzleNormalizer.normalizeForMatch(
              _userGrid[_activeRow][_activeCol],
            ) !=
            ArabicPuzzleNormalizer.normalizeForMatch(
              _solvedGrid[_activeRow][_activeCol]!,
            )) {
      targetR = _activeRow;
      targetC = _activeCol;
    } else {
      outer:
      for (var r = 0; r < widget.payload.rows; r++) {
        for (var c = 0; c < widget.payload.cols; c++) {
          final sol = _solvedGrid[r][c];
          if (sol != null &&
              ArabicPuzzleNormalizer.normalizeForMatch(_userGrid[r][c]) !=
                  ArabicPuzzleNormalizer.normalizeForMatch(sol)) {
            targetR = r;
            targetC = c;
            break outer;
          }
        }
      }
    }
    if (targetR == null || targetC == null) return;

    final purchaser = widget.onPurchaseHint ?? defaultPuzzleHintPurchaser;
    final ok = await purchaser(widget.hintCost, 'mini_crossword_reveal_cell');
    if (!mounted) return;
    if (!ok) {
      setState(() => _notice = 'رصيد الدنانير غير كافٍ للتلميح 🪙');
      return;
    }
    unawaited(HapticService.instance.tap());
    setState(() {
      _hintsUsed++;
      _userGrid[targetR!][targetC!] = _solvedGrid[targetR][targetC]!;
      _activeRow = targetR;
      _activeCol = targetC;
      _advanceCursorInActiveEntry();
    });
    _checkSolved();
  }

  void _checkSolved() {
    for (var r = 0; r < widget.payload.rows; r++) {
      for (var c = 0; c < widget.payload.cols; c++) {
        final expected = _solvedGrid[r][c];
        if (expected == null) continue;
        final normUser = ArabicPuzzleNormalizer.normalizeForMatch(
          _userGrid[r][c],
        );
        final normExpected = ArabicPuzzleNormalizer.normalizeForMatch(expected);
        if (normUser != normExpected) return;
      }
    }
    setState(() {
      _solved = true;
      _notice = 'أحسنت! أتممت الشبكة المتقاطعة بنجاح 🏆';
    });
    widget.onCompleted(
      PuzzleOutcome(
        isCorrect: true,
        hintsUsed: _hintsUsed,
        summaryNote: 'شبكة متقاطعة (${widget.payload.entries.length} كلمات)',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final entry = _activeEntry;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MiniCrosswordClueHeader(
          entry: entry,
          activeIndex: _activeEntryIndex,
          totalEntries: widget.payload.entries.length,
          onPrev: () => _cycleEntry(-1),
          onNext: () => _cycleEntry(1),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final cellSize = ((constraints.maxWidth - 28) / widget.payload.cols)
                .clamp(38.0, 50.0);
            return Column(
              children: List.generate(widget.payload.rows, (r) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(widget.payload.cols, (c) {
                    final expected = _solvedGrid[r][c];
                    if (expected == null) {
                      return Container(
                        width: cellSize,
                        height: cellSize,
                        margin: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      );
                    }
                    final isActive = r == _activeRow && c == _activeCol;
                    final inEntry = _isCellInActiveEntry(r, c);
                    final ch = _userGrid[r][c];
                    final cellBg = _solved
                        ? const Color(0xFF14532D)
                        : isActive
                            ? theme.sovereignAccent
                            : inEntry
                                ? theme.surfaceCard
                                : theme.deepBackground.withValues(alpha: 0.9);
                    return GestureDetector(
                      key: ValueKey('crossword_cell_${r}_$c'),
                      onTap: () => _selectCell(r, c),
                      child: Container(
                        width: cellSize,
                        height: cellSize,
                        margin: const EdgeInsets.all(2.5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: cellBg,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: _solved
                                ? const Color(0xFF4ADE80)
                                : isActive
                                    ? Colors.white
                                    : inEntry
                                        ? theme.sovereignAccent
                                        : theme.sovereignAccent
                                            .withValues(alpha: 0.35),
                            width: isActive ? 2 : 1.3,
                          ),
                        ),
                        child: Text(
                          ch,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: isActive && !_solved
                                ? theme.onAccent
                                : const Color(0xFFFFF8E1),
                          ),
                        ),
                      ),
                    );
                  }),
                );
              }),
            );
          },
        ),
        if (_notice != null) ...[
          const SizedBox(height: 6),
          Text(
            _notice!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _solved ? const Color(0xFF4ADE80) : theme.sovereignAccent,
            ),
          ),
        ],
        const SizedBox(height: 10),
        MiniCrosswordLetterBank(
          letters: _letterBank,
          disabled: _solved || widget.isLocked,
          onTapLetter: _typeLetter,
        ),
        const SizedBox(height: 10),
        PuzzleHintBar(
          primaryHintLabel: 'كشف خانة',
          primaryHintCost: widget.hintCost,
          onPrimaryHint:
              (_solved || widget.isLocked) ? null : _revealActiveCellHint,
          onClear: (_solved || widget.isLocked) ? null : _clearActiveCell,
        ),
      ],
    );
  }
}
