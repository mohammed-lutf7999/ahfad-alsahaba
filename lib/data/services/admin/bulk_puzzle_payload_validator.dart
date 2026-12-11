import '../../../core/arabic_puzzle_normalizer.dart';

/// Pure Dart validator for interactive `puzzlePayload` objects in Mobile Admin
/// bulk JSON imports (`Plan 24 / M50`), maintaining 100% parity with
/// `admin_web/js/modules/bulk_json_validator.js` and `028a`/`030` SQL guards.
class BulkPuzzlePayloadValidator {
  BulkPuzzlePayloadValidator._();

  static const Set<String> validQuestionTypes = {
    'mcq',
    'word_wheel',
    'mini_crossword',
    'letter_tiles',
    'sequence_order',
    'match_pairs',
    'true_false_swipe',
  };

  static bool validate({
    required String rawId,
    required String questionType,
    required Map<String, dynamic> payload,
    required List<String> errors,
  }) {
    if (questionType == 'word_wheel' || questionType == 'letter_tiles') {
      final target =
          (payload['targetWord'] ?? payload['target_word'] ?? '').toString().trim();
      final rawPool = questionType == 'word_wheel'
          ? (payload['wheelLetters'] ?? payload['wheel_letters'])
          : payload['tiles'];
      final pool = rawPool is List
          ? rawPool
              .map((c) => (c ?? '').toString().trim())
              .where((s) => s.isNotEmpty)
              .toList()
          : const <String>[];
      if (target.isEmpty ||
          pool.length < 3 ||
          !ArabicPuzzleNormalizer.isWordFormableFromLetters(target, pool)) {
        errors.add(
          'اللغز $rawId ($questionType): الكلمة المطلوبة "$target" لا يمكن تكوينها من الحروف المتاحة.',
        );
        return false;
      }
      return true;
    }

    if (questionType == 'mini_crossword') {
      final rows = _toInt(payload['rows']);
      final cols = _toInt(payload['cols']);
      final rawEntries = payload['entries'];
      if (rows == null ||
          cols == null ||
          rows < 3 ||
          cols < 3 ||
          rows > 7 ||
          cols > 7) {
        errors.add(
          'المتقاطعة $rawId: أبعاد الشبكة ($rows×$cols) غير صالحة (المسموح 3..7).',
        );
        return false;
      }
      if (rawEntries is! List || rawEntries.isEmpty) {
        errors.add('المتقاطعة $rawId: مصفوفة الكلمات entries فارغة.');
        return false;
      }
      final grid = List.generate(rows, (_) => List<String?>.filled(cols, null));
      for (final rawEntry in rawEntries) {
        if (rawEntry is! Map) {
          errors.add('المتقاطعة $rawId: مدخل كلمة غير صالح.');
          return false;
        }
        final entry = Map<String, dynamic>.from(rawEntry);
        final word = (entry['word'] ?? '').toString().trim();
        final chars = ArabicPuzzleNormalizer.splitLetters(word);
        final r0 = _toInt(entry['row']);
        final c0 = _toInt(entry['col']);
        final isAcross = (entry['isAcross'] as bool?) ??
            (entry['is_across'] as bool?) ??
            true;
        if (chars.length < 2 || r0 == null || c0 == null) {
          errors.add('المتقاطعة $rawId: كلمة غير صالحة "$word".');
          return false;
        }
        for (var i = 0; i < chars.length; i++) {
          final r = isAcross ? r0 : r0 + i;
          final c = isAcross ? c0 + i : c0;
          if (r < 0 || r >= rows || c < 0 || c >= cols) {
            errors.add(
              'المتقاطعة $rawId: الكلمة "$word" تخرج عن حدود الشبكة عند ($r,$c).',
            );
            return false;
          }
          final existing = grid[r][c];
          if (existing != null) {
            final normA = ArabicPuzzleNormalizer.normalizeForMatch(existing);
            final normB = ArabicPuzzleNormalizer.normalizeForMatch(chars[i]);
            if (normA != normB) {
              errors.add(
                'تعارض تقاطع في المتقاطعة $rawId عند الخانة ($r,$c): الحرف "$existing" لا يطابق "${chars[i]}" في "$word".',
              );
              return false;
            }
          } else {
            grid[r][c] = chars[i];
          }
        }
      }
      return true;
    }

    if (questionType == 'sequence_order') {
      final rawSegs = payload['segments'];
      final segs = rawSegs is List
          ? rawSegs
              .map((s) => (s ?? '').toString().trim())
              .where((s) => s.isNotEmpty)
              .toList()
          : const <String>[];
      if (segs.length < 3) {
        errors.add('لغز الترتيب $rawId: يتطلب 3 مقاطع غير فارغة على الأقل.');
        return false;
      }
      return true;
    }

    if (questionType == 'match_pairs') {
      final rawPairs = payload['pairs'];
      if (rawPairs is! List || rawPairs.length < 3) {
        errors.add(
          'لغز التوصيل $rawId: يتطلب 3 أزواج صالحة غير فارغة على الأقل.',
        );
        return false;
      }
      for (final p in rawPairs) {
        if (p is! Map ||
            (p['left'] ?? '').toString().trim().isEmpty ||
            (p['right'] ?? '').toString().trim().isEmpty) {
          errors.add(
            'لغز التوصيل $rawId: يتطلب 3 أزواج صالحة غير فارغة على الأقل.',
          );
          return false;
        }
      }
      return true;
    }

    if (questionType == 'true_false_swipe') {
      if ((payload['statement'] ?? '').toString().trim().isEmpty) {
        errors.add('لغز صح/خطأ $rawId: العبارة statement فارغة.');
        return false;
      }
      return true;
    }

    return true;
  }

  static int? _toInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) {
      return raw.isFinite && raw == raw.truncateToDouble() ? raw.toInt() : null;
    }
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }
}
