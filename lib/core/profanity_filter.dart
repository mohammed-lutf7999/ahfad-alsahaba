import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/local/shared_prefs_service.dart';

class EthicsRule {
  final String word;
  final String matchMode; // 'exact_word' | 'root_substring' | 'regex_guard'
  final String dialectTag;

  const EthicsRule({
    required this.word,
    this.matchMode = 'exact_word',
    this.dialectTag = 'general',
  });

  factory EthicsRule.fromJson(Map<String, dynamic> json) {
    return EthicsRule(
      word: (json['word'] ?? '').toString().trim(),
      matchMode: (json['match_mode'] ?? 'exact_word').toString().trim(),
      dialectTag: (json['dialect_tag'] ?? 'general').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'word': word,
        'match_mode': matchMode,
        'dialect_tag': dialectTag,
      };
}

/// Dynamic ethics & profanity guard mirroring SQL `_evaluate_ethics_text` in `027a`.
///
/// Features:
/// - Arabic normalization (alef/taa/alef-maksura unification, diacritics & tatweel strip,
///   repeated letter squeeze) so stretched spellings like `حـمـاااار` are caught.
/// - Safe word-boundary matching + whitelist protection (`اكسب`, `مكسرات`, `مكتبة`, `تكسير`)
///   so ZERO false positives happen on normal Arabic vocabulary.
/// - Delta-synced with `get_ethics_dictionary_delta` keyed by `ethics_version` (0 extra calls when unchanged).
class ProfanityFilter {
  ProfanityFilter._();

  static const List<EthicsRule> _defaultRules = [
    EthicsRule(word: 'كلب', matchMode: 'exact_word'),
    EthicsRule(word: 'حمار', matchMode: 'exact_word'),
    EthicsRule(word: 'غبي', matchMode: 'exact_word'),
    EthicsRule(word: 'تافه', matchMode: 'exact_word'),
    EthicsRule(word: 'حقير', matchMode: 'exact_word'),
    EthicsRule(word: 'لعنه', matchMode: 'exact_word'),
    EthicsRule(word: 'يلعن', matchMode: 'exact_word'),
    EthicsRule(word: 'شرموط', matchMode: 'root_substring'),
    EthicsRule(word: 'قحبه', matchMode: 'root_substring'),
    EthicsRule(word: 'ابن الكلب', matchMode: 'root_substring'),
    EthicsRule(word: 'منيك', matchMode: 'root_substring'),
    EthicsRule(word: 'خنزير', matchMode: 'exact_word'),
    EthicsRule(word: 'سافل', matchMode: 'exact_word'),
    EthicsRule(word: 'منحط', matchMode: 'exact_word'),
    EthicsRule(word: 'fuck', matchMode: 'root_substring', dialectTag: 'english'),
    EthicsRule(word: 'shit', matchMode: 'root_substring', dialectTag: 'english'),
    EthicsRule(word: 'bitch', matchMode: 'root_substring', dialectTag: 'english'),
    EthicsRule(word: 'asshole', matchMode: 'root_substring', dialectTag: 'english'),
    EthicsRule(word: 'bastard', matchMode: 'root_substring', dialectTag: 'english'),
    EthicsRule(word: 'slut', matchMode: 'exact_word', dialectTag: 'english'),
    EthicsRule(word: 'whore', matchMode: 'exact_word', dialectTag: 'english'),
    EthicsRule(word: 'dick', matchMode: 'exact_word', dialectTag: 'english'),
    EthicsRule(word: 'pussy', matchMode: 'root_substring', dialectTag: 'english'),
  ];

  static const Set<String> _defaultWhitelist = {
    'اكسب',
    'يكسب',
    'كسب',
    'مكسب',
    'مكسرات',
    'مكتبه',
    'تكسير',
    'مكسور',
    'الكلاب',
    'حمار الوحش',
  };

  static List<EthicsRule> _activeRules = List<EthicsRule>.from(_defaultRules);
  static Set<String> _activeWhitelist = Set<String>.from(_defaultWhitelist);
  static int _loadedVersion = 0;
  static bool _syncInFlight = false;

  static final RegExp _linkRegex = RegExp(
    r'(https?://|www\.|t\.me/|discord\.gg|wa\.me/|bit\.ly/|chat\.whatsapp\.com)',
    caseSensitive: false,
  );

  static final RegExp _phoneRegex = RegExp(
    r'(\+?\d[\d\s\-]{8,}\d)',
  );

  static final RegExp _diacriticsAndTatweel = RegExp(r'[\u0640\u064B-\u065F\u0670]');
  static final RegExp _nonWordSpace = RegExp(r'[^\u0621-\u064Aa-z0-9\s]+');
  static final RegExp _multiSpaces = RegExp(r'\s+');
  static final RegExp _repeatChars = RegExp(r'(.)\1{2,}');

  static int get loadedVersion => _loadedVersion;

  /// Normalizes Arabic & Latin text matching server `_normalize_arabic_ethics`.
  static String normalizeText(String raw) {
    var s = raw.trim().toLowerCase();
    if (s.isEmpty) return '';
    s = s.replaceAll(_diacriticsAndTatweel, '');
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    s = s.replaceAll(_nonWordSpace, ' ');
    s = s.replaceAllMapped(_repeatChars, (m) => m.group(1)!);
    s = s.replaceAll(_multiSpaces, ' ').trim();
    return s;
  }

  /// Hydrates cached dynamic ethics rules from SharedPreferences at 0ms.
  static void hydrateFromCache() {
    final cachedJson = SharedPrefsService.getCachedEthicsDictJson();
    final cachedVer = SharedPrefsService.getCachedEthicsVersion();
    if (cachedJson == null || cachedJson.isEmpty) return;
    try {
      final decoded = jsonDecode(cachedJson);
      if (decoded is Map) {
        applyDictionaryPayload(
          Map<String, dynamic>.from(decoded),
          version: cachedVer,
        );
      }
    } catch (e) {
      debugPrint('ProfanityFilter cache hydrate notice: $e');
    }
  }

  /// Applies a dictionary map (`banned_words`, `whitelist_words`) into memory.
  static void applyDictionaryPayload(
    Map<String, dynamic> payload, {
    int? version,
  }) {
    final bannedRaw = payload['banned_words'];
    final whiteRaw = payload['whitelist_words'];
    if (bannedRaw is List && bannedRaw.isNotEmpty) {
      final parsed = bannedRaw
          .whereType<Map>()
          .map((m) => EthicsRule.fromJson(Map<String, dynamic>.from(m)))
          .where((r) => r.word.isNotEmpty)
          .toList();
      if (parsed.isNotEmpty) {
        _activeRules = parsed;
      }
    }
    if (whiteRaw is List) {
      final whites = whiteRaw
          .map((e) => normalizeText(e.toString()))
          .where((w) => w.isNotEmpty)
          .toSet();
      _activeWhitelist = {..._defaultWhitelist, ...whites};
    }
    if (version != null && version > 0) {
      _loadedVersion = version;
    }
  }

  /// Resets in-memory rules to defaults (primarily for deterministic unit tests).
  @visibleForTesting
  static void resetToDefaultsForTesting() {
    _activeRules = List<EthicsRule>.from(_defaultRules);
    _activeWhitelist = Set<String>.from(_defaultWhitelist);
    _loadedVersion = 0;
  }

  /// Fetches dictionary delta ONLY when `serverEthicsVersion > cachedVersion`.
  static Future<void> syncIfNeeded({required int serverEthicsVersion}) async {
    if (serverEthicsVersion <= 0 || _syncInFlight) return;
    hydrateFromCache();
    final cachedVer = SharedPrefsService.getCachedEthicsVersion();
    if (cachedVer >= serverEthicsVersion && _loadedVersion >= serverEthicsVersion) {
      return;
    }

    SupabaseClient? client;
    try {
      client = Supabase.instance.client;
    } catch (_) {
      return;
    }

    _syncInFlight = true;
    try {
      final raw = await client.rpc(
        'get_ethics_dictionary_delta',
        params: {'p_client_version': cachedVer},
      ).timeout(const Duration(seconds: 5));
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        final ver = (map['ethics_version'] as num?)?.toInt() ?? serverEthicsVersion;
        if (map['changed'] == true) {
          applyDictionaryPayload(map, version: ver);
          await SharedPrefsService.setCachedEthicsDictJson(jsonEncode(map));
        }
        await SharedPrefsService.setCachedEthicsVersion(ver);
        _loadedVersion = ver;
      }
    } catch (e) {
      debugPrint('ProfanityFilter delta sync deferred: $e');
    } finally {
      _syncInFlight = false;
    }
  }

  /// Returns `true` if [input] contains banned profanity, spam links, or phone numbers.
  static bool containsInappropriateContent(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return false;
    if (_linkRegex.hasMatch(trimmed) || _phoneRegex.hasMatch(trimmed)) {
      return true;
    }

    final normalized = normalizeText(trimmed);
    if (normalized.isEmpty) return false;

    final rawTokens = normalized.split(' ').where((t) => t.isNotEmpty).toList();
    final nonWhitelistedTokens = rawTokens
        .where((token) => !_activeWhitelist.contains(token))
        .toList();
    final filteredJoined = nonWhitelistedTokens.join(' ');
    final compactFiltered = nonWhitelistedTokens.join('');

    for (final rule in _activeRules) {
      if (rule.matchMode == 'regex_guard') {
        try {
          if (RegExp(rule.word, caseSensitive: false).hasMatch(trimmed)) {
            return true;
          }
        } catch (_) {
          // Ignore malformed regex cleanly.
        }
        continue;
      }

      final cleanRule = normalizeText(rule.word);
      if (cleanRule.isEmpty) continue;

      if (rule.matchMode == 'exact_word') {
        if (cleanRule.contains(' ')) {
          if (' $filteredJoined '.contains(' $cleanRule ')) return true;
        } else {
          if (nonWhitelistedTokens.contains(cleanRule)) return true;
        }
      } else {
        // root_substring (checked strictly against non-whitelisted tokens)
        final compactRule = cleanRule.replaceAll(' ', '');
        if (filteredJoined.contains(cleanRule) ||
            (compactRule.length >= 3 && compactFiltered.contains(compactRule))) {
          return true;
        }
      }
    }

    return false;
  }

  /// Validates a chat message before sending and returns an Arabic notice if invalid, or `null` if valid.
  static String? validateMessage(String input, {int maxChars = 250}) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return 'اكتب رسالة قصيرة أولاً';
    }
    if (trimmed.length > maxChars) {
      return 'الحد الأقصى للرسالة هو $maxChars حرفاً';
    }
    if (containsInappropriateContent(trimmed)) {
      return 'يرجى الالتزام بالآداب الإسلامية وتجنب الألفاظ أو الروابط المخالفة';
    }
    return null;
  }
}
