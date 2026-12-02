import 'package:flutter/services.dart';

/// Standard Philippine PSGC PWD ID format: `RR-PPMM-BBB-NNNNNNN`
/// - `RR`: 2-digit Region code
/// - `PPMM`: 4-digit Province (2) + Municipality/City (2) code
/// - `BBB`: 3-digit Barangay code
/// - `NNNNNNN`: 5 to 7 sequential registration digits (7 in standard PSGC, 5–6 in some LGUs)
final RegExp kPwdIdRegex = RegExp(r'^\d{2}-\d{4}-\d{3}-\d{5,7}$');

/// Returns true if [raw] matches the PSGC PWD ID format `RR-PPMM-BBB-NNNNNNN`
/// (with 5 to 7 trailing digits).
bool isValidPwdIdNumber(String raw) => kPwdIdRegex.hasMatch(raw.trim());

/// Formats a raw string of digits into `RR-PPMM-BBB-NNNNNNN` (capped at 16 digits).
String formatPwdIdDigits(String raw) {
  final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
  final capped = digitsOnly.length > 16
      ? digitsOnly.substring(0, 16)
      : digitsOnly;

  final buffer = StringBuffer();
  for (var i = 0; i < capped.length; i++) {
    if (i == 2 || i == 6 || i == 9) {
      buffer.write('-');
    }
    buffer.write(capped[i]);
  }
  return buffer.toString();
}

/// Auto-hyphenating [TextInputFormatter] for Philippine PSGC PWD ID numbers
/// (`RR-PPMM-BBB-NNNNNNN`), allowing digits only and maintaining cursor position.
class PwdIdInputFormatter extends TextInputFormatter {
  const PwdIdInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = formatPwdIdDigits(newValue.text);

    // Count how many digits appear before the incoming cursor position so
    // editing mid-string or backspacing over hyphens keeps the caret aligned.
    final rawCursor = newValue.selection.end.clamp(0, newValue.text.length);
    var digitsBeforeCursor = 0;
    for (var i = 0; i < rawCursor; i++) {
      final codeUnit = newValue.text.codeUnitAt(i);
      if (codeUnit >= 0x30 && codeUnit <= 0x39) {
        digitsBeforeCursor++;
      }
    }
    if (digitsBeforeCursor > 16) {
      digitsBeforeCursor = 16;
    }

    var targetOffset = 0;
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
