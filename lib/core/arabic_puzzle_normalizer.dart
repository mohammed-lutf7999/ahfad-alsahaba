/// Arabic text normalizer & letter-bag validator for the Plan 22 Multi-Mode
/// Puzzle Engine (Word Wheel, Mini Crossword, Letter Tiles, and Sequence Order).
///
/// Display text keeps full classical Arabic diacritics (تشكيل), while matching
/// compares normalized base letters so players are never penalized for hamza
/// variants (`أ/إ/آ/ا`), tatweel (`ـ`), or final `ة/ه` / `ى/ي` conventions.
class ArabicPuzzleNormalizer {
  ArabicPuzzleNormalizer._();

  /// Unicode range covering Arabic Harakat / Tashkeel (`U+064B..U+065F`),
  /// Superscript Alef (`U+0670`), and Quranic annotation marks (`U+06D6..U+06ED`).
  static final RegExp _diacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );

  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  /// Removes Arabic diacritics (تشكيل) and tatweel (`ـ`) while keeping base letters.
  static String stripDiacritics(String input) {
    if (input.isEmpty) return '';
    return input.replaceAll(_diacriticsRegex, '');
  }

  /// Normalizes an Arabic string for deterministic puzzle answer verification.
  static String normalizeForMatch(
    String input, {
    bool normalizeTehMarbuta = true,
    bool normalizeAlefMaksura = true,
    bool stripSpaces = true,
  }) {
    if (input.isEmpty) return '';
    var s = stripDiacritics(input).trim();
    // Unify all Alef forms (أ إ آ ٱ -> ا)
    s = s
        .replaceAll('\u0622', '\u0627') // آ -> ا
        .replaceAll('\u0623', '\u0627') // أ -> ا
        .replaceAll('\u0625', '\u0627') // إ -> ا
        .replaceAll('\u0671', '\u0627') // ٱ -> ا
        .replaceAll('\u0624', '\u0648') // ؤ -> و
        .replaceAll('\u0626', '\u064A'); // ئ -> ي

    if (normalizeTehMarbuta) {
      s = s.replaceAll('\u0629', '\u0647'); // ة -> ه
    }
    if (normalizeAlefMaksura) {
      s = s.replaceAll('\u0649', '\u064A'); // ى -> ي
    }

    if (stripSpaces) {
      s = s.replaceAll(_whitespaceRegex, '');
    } else {
      s = s.replaceAll(_whitespaceRegex, ' ');
    }
    return s;
  }

  /// Splits an Arabic word into individual base letters (without diacritics or spaces),
  /// preserving visual letter forms (`أ`, `ة`, `ى`) for tile & crossword cells.
  static List<String> splitLetters(String word) {
    final cleaned = stripDiacritics(word).replaceAll(_whitespaceRegex, '');
    if (cleaned.isEmpty) return const <String>[];
    return cleaned.runes.map((r) => String.fromCharCode(r)).toList();
  }

  /// Returns `true` if [attempt] matches any target in [acceptedAnswers]
  /// after Arabic normalization.
  static bool matchesAny(
    String attempt,
    List<String> acceptedAnswers, {
    bool normalizeTehMarbuta = true,
    bool normalizeAlefMaksura = true,
  }) {
    final normAttempt = normalizeForMatch(
      attempt,
      normalizeTehMarbuta: normalizeTehMarbuta,
      normalizeAlefMaksura: normalizeAlefMaksura,
    );
    if (normAttempt.isEmpty) return false;
    for (final candidate in acceptedAnswers) {
      final normCandidate = normalizeForMatch(
        candidate,
        normalizeTehMarbuta: normalizeTehMarbuta,
        normalizeAlefMaksura: normalizeAlefMaksura,
      );
      if (normCandidate.isNotEmpty && normAttempt == normCandidate) {
        return true;
      }
    }
    return false;
  }

  /// Validates that every normalized letter of [word] can be formed using the
  /// available letter multiset in [letterPool] (each pool slot used at most once).
  static bool isWordFormableFromLetters(String word, List<String> letterPool) {
    final needed = normalizeForMatch(word);
    if (needed.isEmpty) return false;

    final counts = <String, int>{};
    for (final raw in letterPool) {
      final norm = normalizeForMatch(raw);
      for (final rune in norm.runes) {
        final ch = String.fromCharCode(rune);
        counts[ch] = (counts[ch] ?? 0) + 1;
      }
    }

    for (final rune in needed.runes) {
      final ch = String.fromCharCode(rune);
      final remaining = counts[ch] ?? 0;
      if (remaining <= 0) return false;
      counts[ch] = remaining - 1;
    }
    return true;
  }
}
