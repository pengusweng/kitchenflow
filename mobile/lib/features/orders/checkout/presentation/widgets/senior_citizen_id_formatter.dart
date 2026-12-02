import 'package:flutter/services.dart';

/// Standardized Philippine Senior Citizen (OSCA) ID format: `OSCA-YYYY-NNNNNN`
/// - `OSCA-`: Auto-prefixed Office for Senior Citizens Affairs tag
/// - `YYYY`: 4-digit year
/// - `NNNNNN`: 5 to 7 sequential registration digits
final RegExp kSeniorCitizenIdRegex = RegExp(r'^OSCA-\d{4}-\d{5,7}$');

/// Returns true if [raw] matches `OSCA-YYYY-NNNNNN` (with 5 to 7 trailing digits).
bool isValidSeniorCitizenIdNumber(String raw) =>
    kSeniorCitizenIdRegex.hasMatch(raw.trim());

/// Formats raw input into `OSCA-YYYY-NNNNNNN` (capped at 11 digits: 4 year + up
/// to 7 sequential digits). Also allows typing the `OSCA` / `OSCA-` prefix
/// manually before entering digits, and clears cleanly to `''`.
String formatSeniorCitizenId(String raw) {
  final upper = raw.toUpperCase();
  final digitsOnly = upper.replaceAll(RegExp(r'[^0-9]'), '');

  if (digitsOnly.isNotEmpty) {
    final capped = digitsOnly.length > 11
        ? digitsOnly.substring(0, 11)
        : digitsOnly;

    final buffer = StringBuffer('OSCA-');
    for (var i = 0; i < capped.length; i++) {
      if (i == 4) {
        buffer.write('-');
      }
      buffer.write(capped[i]);
    }
    return buffer.toString();
  }

  // No digits yet: allow typing `O`, `OS`, `OSC`, `OSCA`, `OSCA-` naturally.
  final letters = upper.replaceAll(RegExp(r'[^A-Z]'), '');
  const prefix = 'OSCA';
  var matched = 0;
  for (var i = 0; i < letters.length && matched < prefix.length; i++) {
    if (letters[i] == prefix[matched]) {
      matched++;
    }
  }
  if (matched == 0) return '';
  final builtPrefix = prefix.substring(0, matched);
  if (matched == prefix.length && upper.contains('-')) {
    return '$builtPrefix-';
  }
  return builtPrefix;
}

/// Auto-prefixing and auto-hyphenating [TextInputFormatter] for Senior Citizen
/// (OSCA) ID numbers (`OSCA-YYYY-NNNNNN`), supporting both manual `OSCA-`
/// typing and direct digit entry while preserving cursor position.
class SeniorCitizenIdInputFormatter extends TextInputFormatter {
  const SeniorCitizenIdInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = formatSeniorCitizenId(newValue.text);
    if (formatted.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final hasDigits = RegExp(r'[0-9]').hasMatch(formatted);
    if (!hasDigits) {
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }

    final rawCursor = newValue.selection.end.clamp(0, newValue.text.length);
    var digitsBeforeCursor = 0;
    for (var i = 0; i < rawCursor; i++) {
      final codeUnit = newValue.text.codeUnitAt(i);
      if (codeUnit >= 0x30 && codeUnit <= 0x39) {
        digitsBeforeCursor++;
      }
    }
    if (digitsBeforeCursor > 11) {
      digitsBeforeCursor = 11;
    }

    // Start after the fixed 'OSCA-' prefix (5 chars)
    var targetOffset = 5;
    var seenDigits = 0;
    while (targetOffset < formatted.length && seenDigits < digitsBeforeCursor) {
      final codeUnit = formatted.codeUnitAt(targetOffset);
      if (codeUnit >= 0x30 && codeUnit <= 0x39) {
        seenDigits++;
      }
      targetOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: targetOffset),
    );
  }
}
