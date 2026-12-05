import '../../core/arabic_puzzle_normalizer.dart';

/// Supported interactive question & puzzle modes (Plan 22 / M39).
enum QuestionType {
  mcq('mcq'),
  wordWheel('word_wheel'),
  miniCrossword('mini_crossword'),
  letterTiles('letter_tiles'),
  sequenceOrder('sequence_order'),
  matchPairs('match_pairs'),
  trueFalseSwipe('true_false_swipe');

  final String wireName;
  const QuestionType(this.wireName);

  static QuestionType fromWire(String? raw) {
    final cleaned = raw?.trim().toLowerCase() ?? '';
    for (final t in QuestionType.values) {
      if (t.wireName == cleaned) return t;
    }
    return QuestionType.mcq;
  }

  String get arabicLabel {
    switch (this) {
      case QuestionType.mcq:
        return 'اختيار متعدد';
      case QuestionType.wordWheel:
        return 'عجلة الحروف';
      case QuestionType.miniCrossword:
        return 'كلمات متقاطعة';
      case QuestionType.letterTiles:
        return 'تركيب الحروف';
      case QuestionType.sequenceOrder:
        return 'ترتيب المقاطع';
      case QuestionType.matchPairs:
        return 'وصل الأزواج';
      case QuestionType.trueFalseSwipe:
        return 'صح أم خطأ';
    }
  }
}

/// Payload for `QuestionType.wordWheel` (كلمات كراش circular letter wheel).
class WordWheelPayload {
  final String targetWord;
  final List<String> wheelLetters;
  final List<String> acceptedAnswers;
  final List<String> bonusWords;
  final List<int> hintLetterIndices;

  const WordWheelPayload({
    required this.targetWord,
    required this.wheelLetters,
    this.acceptedAnswers = const [],
    this.bonusWords = const [],
    this.hintLetterIndices = const [],
  });

  List<String> get effectiveAcceptedAnswers =>
      acceptedAnswers.isNotEmpty ? acceptedAnswers : [targetWord];

  bool get isValid =>
      targetWord.trim().isNotEmpty &&
      wheelLetters.length >= 3 &&
      ArabicPuzzleNormalizer.isWordFormableFromLetters(
        targetWord,
        wheelLetters,
      );

  factory WordWheelPayload.fromJson(Map<String, dynamic> json) {
    final target = (json['targetWord'] ?? json['target_word'] ?? '').toString().trim();
    final letters = ((json['wheelLetters'] ?? json['wheel_letters']) as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final accepted = ((json['acceptedAnswers'] ?? json['accepted_answers']) as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final bonus = ((json['bonusWords'] ?? json['bonus_words']) as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final hints = ((json['hintLetterIndices'] ?? json['hint_letter_indices']) as List? ?? const [])
        .map((e) => (e as num).toInt())
        .toList();
    return WordWheelPayload(
      targetWord: target,
      wheelLetters: letters,
      acceptedAnswers: accepted,
      bonusWords: bonus,
      hintLetterIndices: hints,
    );
  }

  Map<String, dynamic> toJson() => {
        'targetWord': targetWord,
        'wheelLetters': wheelLetters,
        'acceptedAnswers': effectiveAcceptedAnswers,
        if (bonusWords.isNotEmpty) 'bonusWords': bonusWords,
        if (hintLetterIndices.isNotEmpty) 'hintLetterIndices': hintLetterIndices,
      };
}

/// Single across/down word entry inside a `MiniCrosswordPayload` (`5x5` / `6x6`).
class MiniCrosswordEntry {
  final String id;
  final String word;
  final String clue;
  final int row;
  final int col;
  final bool isAcross;

  const MiniCrosswordEntry({
    required this.id,
    required this.word,
    required this.clue,
    required this.row,
    required this.col,
    required this.isAcross,
  });

  List<String> get letters => ArabicPuzzleNormalizer.splitLetters(word);

  factory MiniCrosswordEntry.fromJson(Map<String, dynamic> json) {
    return MiniCrosswordEntry(
      id: (json['id'] ?? '').toString().trim(),
      word: (json['word'] ?? '').toString().trim(),
      clue: (json['clue'] ?? '').toString().trim(),
      row: (json['row'] as num?)?.toInt() ?? 0,
      col: (json['col'] as num?)?.toInt() ?? 0,
      isAcross: json['isAcross'] as bool? ?? json['is_across'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'word': word,
        'clue': clue,
        'row': row,
        'col': col,
        'isAcross': isAcross,
      };
}

/// Payload for `QuestionType.miniCrossword` (`5x5` or `6x6` Arabic crossword).
class MiniCrosswordPayload {
  final int rows;
  final int cols;
  final List<MiniCrosswordEntry> entries;
  final List<String> letterBank;

  const MiniCrosswordPayload({
    required this.rows,
    required this.cols,
    required this.entries,
    this.letterBank = const [],
  });

  /// Builds the solved 2D character grid (`null` for blocked cells) and returns
  /// `null` if any entry goes out of bounds or causes a conflicting intersection.
  List<List<String?>>? buildSolvedGrid() {
    if (rows < 3 || cols < 3 || rows > 7 || cols > 7 || entries.isEmpty) {
      return null;
    }
    final grid = List.generate(rows, (_) => List<String?>.filled(cols, null));
    for (final entry in entries) {
      final chars = entry.letters;
      if (chars.length < 2) return null;
      for (var i = 0; i < chars.length; i++) {
        final r = entry.isAcross ? entry.row : entry.row + i;
        final c = entry.isAcross ? entry.col + i : entry.col;
        if (r < 0 || r >= rows || c < 0 || c >= cols) return null;
        final existing = grid[r][c];
        if (existing != null) {
          final normA = ArabicPuzzleNormalizer.normalizeForMatch(existing);
          final normB = ArabicPuzzleNormalizer.normalizeForMatch(chars[i]);
          if (normA != normB) return null;
        } else {
          grid[r][c] = chars[i];
        }
      }
    }
    return grid;
  }

  bool get isValid => buildSolvedGrid() != null;

  factory MiniCrosswordPayload.fromJson(Map<String, dynamic> json) {
    final rows = (json['rows'] as num?)?.toInt() ?? 5;
    final cols = (json['cols'] as num?)?.toInt() ?? 5;
    final rawEntries = (json['entries'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => MiniCrosswordEntry.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final bank = ((json['letterBank'] ?? json['letter_bank']) as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return MiniCrosswordPayload(
      rows: rows,
      cols: cols,
      entries: rawEntries,
      letterBank: bank,
    );
  }

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'entries': entries.map((e) => e.toJson()).toList(),
        if (letterBank.isNotEmpty) 'letterBank': letterBank,
      };
}

/// Payload for `QuestionType.letterTiles` (scrambled letter tiles rack).
class LetterTilesPayload {
  final String targetWord;
  final List<String> tiles;
  final List<String> acceptedAnswers;

  const LetterTilesPayload({
    required this.targetWord,
    required this.tiles,
    this.acceptedAnswers = const [],
  });

  List<String> get effectiveAcceptedAnswers =>
      acceptedAnswers.isNotEmpty ? acceptedAnswers : [targetWord];

  bool get isValid =>
      targetWord.trim().isNotEmpty &&
      tiles.length >= 3 &&
      ArabicPuzzleNormalizer.isWordFormableFromLetters(targetWord, tiles);

  factory LetterTilesPayload.fromJson(Map<String, dynamic> json) {
    final target = (json['targetWord'] ?? json['target_word'] ?? '').toString().trim();
    final tiles = (json['tiles'] as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final accepted = ((json['acceptedAnswers'] ?? json['accepted_answers']) as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return LetterTilesPayload(
      targetWord: target,
      tiles: tiles,
      acceptedAnswers: accepted,
    );
  }

  Map<String, dynamic> toJson() => {
        'targetWord': targetWord,
        'tiles': tiles,
        'acceptedAnswers': effectiveAcceptedAnswers,
      };
}

/// Payload for `QuestionType.sequenceOrder` (verse / hadith / quote segment ordering).
class SequenceOrderPayload {
  final List<String> segments;
  final String reference;

  const SequenceOrderPayload({
    required this.segments,
    this.reference = '',
  });

  bool get isValid => segments.length >= 3 && segments.every((s) => s.trim().isNotEmpty);

  factory SequenceOrderPayload.fromJson(Map<String, dynamic> json) {
    final segs = (json['segments'] as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return SequenceOrderPayload(
      segments: segs,
      reference: (json['reference'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'segments': segments,
        if (reference.isNotEmpty) 'reference': reference,
      };
}

/// Single pair item in `MatchPairsPayload`.
class MatchPairItem {
  final String id;
  final String left;
  final String right;

  const MatchPairItem({
    required this.id,
    required this.left,
    required this.right,
  });

  factory MatchPairItem.fromJson(Map<String, dynamic> json) {
    return MatchPairItem(
      id: (json['id'] ?? '').toString().trim(),
      left: (json['left'] ?? '').toString().trim(),
      right: (json['right'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'left': left, 'right': right};
}

/// Payload for `QuestionType.matchPairs` (`4x4` rapid matching).
class MatchPairsPayload {
  final List<MatchPairItem> pairs;
  final int timeLimitSeconds;

  const MatchPairsPayload({
    required this.pairs,
    this.timeLimitSeconds = 25,
  });

  bool get isValid =>
      pairs.length >= 3 &&
      pairs.every((p) => p.id.isNotEmpty && p.left.isNotEmpty && p.right.isNotEmpty);

  factory MatchPairsPayload.fromJson(Map<String, dynamic> json) {
    final raw = (json['pairs'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => MatchPairItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final sec = (json['timeLimitSeconds'] ?? json['time_limit_seconds'] as num?)?.toInt() ?? 25;
    return MatchPairsPayload(
      pairs: raw,
      timeLimitSeconds: sec.clamp(10, 90),
    );
  }

  Map<String, dynamic> toJson() => {
        'pairs': pairs.map((p) => p.toJson()).toList(),
        'timeLimitSeconds': timeLimitSeconds,
      };
}

/// Payload for `QuestionType.trueFalseSwipe` (rapid right/left swipe card).
class TrueFalseSwipePayload {
  final String statement;
  final bool isTrue;
  final String correctionNote;

  const TrueFalseSwipePayload({
    required this.statement,
    required this.isTrue,
    this.correctionNote = '',
  });

  bool get isValid => statement.trim().isNotEmpty;

  factory TrueFalseSwipePayload.fromJson(Map<String, dynamic> json) {
    return TrueFalseSwipePayload(
      statement: (json['statement'] ?? '').toString().trim(),
      isTrue: json['isTrue'] as bool? ?? json['is_true'] as bool? ?? true,
      correctionNote: (json['correctionNote'] ?? json['correction_note'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'statement': statement,
        'isTrue': isTrue,
        if (correctionNote.isNotEmpty) 'correctionNote': correctionNote,
      };
}
