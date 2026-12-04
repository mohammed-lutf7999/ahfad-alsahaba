import 'package:flutter/services.dart';

/// Unified helper for normalizing invite PINs (private rooms & live arenas) and
/// player codes (`SAH-XXXX`) across Arabic-Indic, Persian, and Western keyboards.
class InviteCodeNormalizer {
  const InviteCodeNormalizer._();

  static const Map<String, String> _digitMap = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
  };

  /// Converts Arabic-Indic (`٠-٩`) and Persian (`۰-۹`) digits into ASCII `0-9`.
  static String toWesternDigits(String input) {
    if (input.isEmpty) return '';
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      buffer.write(_digitMap[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// Extracts a numeric PIN of [length] digits from raw keyboard input or a
  /// pasted WhatsApp/chat invitation message (supports `842 - 190`, `٨٤٢١٩٠`,
  /// and full share text containing numbers).
  static String extractNumericPin(String input, {required int length}) {
    final western = toWesternDigits(input);
    if (western.isEmpty) return '';

    // 1) Prefer an exact grouped pattern like "842 - 190" or "842-190" for 6-digit PINs.
    if (length == 6) {
      final grouped =
          RegExp(r'(?<!\d)(\d{3})\s*[-–—]\s*(\d{3})(?!\d)').firstMatch(western);
      if (grouped != null) {
        return '${grouped.group(1)}${grouped.group(2)}';
      }
    }

    // 2) Prefer an exact standalone run of [length] digits (safe for pasted share text).
    final exactRun =
        RegExp('(?<!\\d)(\\d{$length})(?!\\d)').firstMatch(western);
    if (exactRun != null) {
      return exactRun.group(1)!;
    }

    // 3) Fallback: strip all non-digits and take up to [length] digits.
    final onlyDigits = western.replaceAll(RegExp(r'[^0-9]'), '');
    if (onlyDigits.length <= length) return onlyDigits;
    return onlyDigits.substring(0, length);
  }

  /// Normalizes a knight/friend code (e.g. `" sah - ١٢٣٤ "` -> `"SAH-1234"`).
  static String normalizePlayerCode(String input) {
    final western = toWesternDigits(input);
    return western.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  }
}

/// [TextInputFormatter] that converts Arabic-Indic/Persian digits to ASCII `0-9`
/// on the fly, strips formatting characters (spaces, dashes), and extracts valid
/// PIN digits even when pasting a full WhatsApp invitation message.
class NumericPinInputFormatter extends TextInputFormatter {
  const NumericPinInputFormatter({required this.maxLength});

  final int maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    final clean = raw.length > maxLength + 1
        ? InviteCodeNormalizer.extractNumericPin(raw, length: maxLength)
        : InviteCodeNormalizer.toWesternDigits(raw)
            .replaceAll(RegExp(r'[^0-9]'), '');

    final clamped =
        clean.length > maxLength ? clean.substring(0, maxLength) : clean;

    return TextEditingValue(
      text: clamped,
      selection: TextSelection.collapsed(offset: clamped.length),
      composing: TextRange.empty,
    );
  }
}
