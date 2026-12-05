import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_payload_models.dart';
import 'puzzle_contracts.dart';
import 'puzzle_hint_bar.dart';

/// Rapid two-column RTL matching board («وصل الأزواج السريع»).
/// Tap a card on the right column, then tap its partner on the left column.
class MatchPairsBoard extends StatefulWidget {
  final MatchPairsPayload payload;
  final bool isLocked;
  final PuzzleCompletedCallback onCompleted;
  final PuzzleHintPurchaser? onPurchaseHint;
  final int hintCost;

  const MatchPairsBoard({
    super.key,
    required this.payload,
    required this.onCompleted,
    this.isLocked = false,
    this.onPurchaseHint,
    this.hintCost = 20,
  });

  @override
  State<MatchPairsBoard> createState() => _MatchPairsBoardState();
}

class _MatchPairsBoardState extends State<MatchPairsBoard> {
  late List<MatchPairItem> _rightColumnOrder;
  String? _selectedLeftId;
  String? _wrongLeftId;
  String? _wrongRightId;
  final Set<String> _matchedIds = {};
  bool _solved = false;
  int _hintsUsed = 0;
  String? _notice;
  Timer? _mismatchTimer;

  @override
  void initState() {
    super.initState();
    _initPuzzle();
  }

  @override
  void didUpdateWidget(covariant MatchPairsBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload.pairs.map((p) => p.id).join(',') !=
        widget.payload.pairs.map((p) => p.id).join(',')) {
      _mismatchTimer?.cancel();
      _initPuzzle();
    }
  }

  void _initPuzzle() {
    final pairs = widget.payload.pairs;
    // Deterministic rotated shuffle so matching cards are never trivially aligned
    _rightColumnOrder = List.generate(
      pairs.length,
      (i) => pairs[(i + 1) % pairs.length],
    );
    _selectedLeftId = null;
    _wrongLeftId = null;
    _wrongRightId = null;
    _matchedIds.clear();
    _solved = false;
    _hintsUsed = 0;
    _notice = 'اختر بطاقة من اليمين ثم ما يطابقها من اليسار';
  }

  @override
  void dispose() {
    _mismatchTimer?.cancel();
    _mismatchTimer = null;
    super.dispose();
  }

  void _tapLeft(String id) {
    if (_solved || widget.isLocked || _matchedIds.contains(id)) return;
    unawaited(HapticService.instance.tap());
    setState(() {
      _selectedLeftId = _selectedLeftId == id ? null : id;
      _wrongLeftId = null;
      _wrongRightId = null;
    });
  }

  void _tapRight(String id) {
    if (_solved ||
        widget.isLocked ||
        _matchedIds.contains(id) ||
        _selectedLeftId == null) {
      return;
    }
    if (_selectedLeftId == id) {
      unawaited(HapticService.instance.correct());
      unawaited(SoundService().playCorrect());
      setState(() {
        _matchedIds.add(id);
        _selectedLeftId = null;
        _wrongLeftId = null;
        _wrongRightId = null;
        _notice = _matchedIds.length == widget.payload.pairs.length
            ? 'أحسنت! تم وصل جميع الأزواج بنجاح 🏆'
            : 'مطابقة صحيحة! (${_matchedIds.length}/${widget.payload.pairs.length})';
      });
      if (_matchedIds.length == widget.payload.pairs.length) {
        _solved = true;
        widget.onCompleted(
          PuzzleOutcome(
            isCorrect: true,
            hintsUsed: _hintsUsed,
            summaryNote: 'وصل الأزواج (${widget.payload.pairs.length})',
          ),
        );
      }
      return;
    }

    unawaited(HapticService.instance.wrong());
    final badLeft = _selectedLeftId;
    setState(() {
      _wrongLeftId = badLeft;
      _wrongRightId = id;
      _selectedLeftId = null;
      _notice = 'غير متطابقين — جرّب زوجاً آخر';
    });
    _mismatchTimer?.cancel();
    _mismatchTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      setState(() {
        _wrongLeftId = null;
        _wrongRightId = null;
      });
    });
  }

  Future<void> _useRevealPairHint() async {
    if (_solved || widget.isLocked) return;
    MatchPairItem? nextPair;
    for (final p in widget.payload.pairs) {
      if (!_matchedIds.contains(p.id)) {
        nextPair = p;
        break;
      }
    }
    if (nextPair == null) return;

    final purchaser = widget.onPurchaseHint ?? defaultPuzzleHintPurchaser;
    final ok = await purchaser(widget.hintCost, 'match_pairs_reveal_pair');
    if (!mounted) return;
    if (!ok) {
      setState(() => _notice = 'رصيد الدنانير غير كافٍ للتلميح 🪙');
      return;
    }
    unawaited(HapticService.instance.correct());
    setState(() {
      _hintsUsed++;
      _matchedIds.add(nextPair!.id);
      _selectedLeftId = null;
      _notice = 'تم وصل «${nextPair.left} ↔ ${nextPair.right}»';
    });
    if (_matchedIds.length == widget.payload.pairs.length) {
      _solved = true;
      widget.onCompleted(
        PuzzleOutcome(
          isCorrect: true,
          hintsUsed: _hintsUsed,
          summaryNote: 'وصل الأزواج (${widget.payload.pairs.length})',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final leftPairs = widget.payload.pairs;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_notice != null) ...[
          Text(
            _notice!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _solved
                  ? const Color(0xFF4ADE80)
                  : _wrongLeftId != null
                      ? const Color(0xFFFCA5A5)
                      : theme.textMuted,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: leftPairs.map((p) {
                  final matched = _matchedIds.contains(p.id);
                  final selected = _selectedLeftId == p.id;
                  final wrong = _wrongLeftId == p.id;
                  return _buildPairTile(
                    key: ValueKey('pair_left_${p.id}'),
                    text: p.left,
                    matched: matched,
                    selected: selected,
                    wrong: wrong,
                    theme: theme,
                    onTap: () => _tapLeft(p.id),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                children: _rightColumnOrder.map((p) {
                  final matched = _matchedIds.contains(p.id);
                  final wrong = _wrongRightId == p.id;
                  return _buildPairTile(
                    key: ValueKey('pair_right_${p.id}'),
                    text: p.right,
                    matched: matched,
                    selected: false,
                    wrong: wrong,
                    theme: theme,
                    onTap: () => _tapRight(p.id),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        PuzzleHintBar(
          primaryHintLabel: 'كشف زوج صحيح',
          primaryHintCost: widget.hintCost,
          onPrimaryHint:
              (_solved || widget.isLocked) ? null : _useRevealPairHint,
        ),
      ],
    );
  }

  Widget _buildPairTile({
    required Key key,
    required String text,
    required bool matched,
    required bool selected,
    required bool wrong,
    required AppCustomTheme theme,
    required VoidCallback onTap,
  }) {
    Color bg = theme.surfaceCard.withValues(alpha: 0.88);
    Color border = theme.sovereignAccent.withValues(alpha: 0.45);
    Color fg = const Color(0xFFFFF8E1);

    if (matched) {
      bg = const Color(0xFF14532D).withValues(alpha: 0.72);
      border = const Color(0xFF4ADE80);
    } else if (wrong) {
      bg = const Color(0xFF7F1D1D);
      border = const Color(0xFFF87171);
    } else if (selected) {
      bg = theme.sovereignAccent;
      border = Colors.white;
      fg = theme.onAccent;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: matched ? 0.6 : 1.0,
        child: InkWell(
          key: key,
          onTap: (matched || _solved || widget.isLocked) ? null : onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: border, width: selected ? 2 : 1.4),
            ),
            child: Text(
              matched ? '✓ $text' : text,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                height: 1.3,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
