import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';

/// Tactile numeric keypad modeled after commercial POS checkouts in light mode.
///
/// Features:
/// - 12 circular keypad buttons (7-8-9, 4-5-6, 1-2-3, ⌫-0-.)
/// - Crisp white surface with ink typography and subtle elevation
/// - Backspace tap removes digit; long press clears input
class CheckoutNumericKeypad extends StatelessWidget {
  const CheckoutNumericKeypad({
    super.key,
    required this.onDigitPressed,
    required this.onBackspace,
    this.onClear,
  });

  final ValueChanged<String> onDigitPressed;
  final VoidCallback onBackspace;
  final VoidCallback? onClear;

  static const _rows = [
    ['7', '8', '9'],
    ['4', '5', '6'],
    ['1', '2', '3'],
    ['⌫', '0', '.'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var rowIndex = 0; rowIndex < _rows.length; rowIndex++) ...[
          if (rowIndex > 0) const SizedBox(height: KkfcSpace.s12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var colIndex = 0;
                  colIndex < _rows[rowIndex].length;
                  colIndex++) ...[
                if (colIndex > 0) const SizedBox(width: KkfcSpace.s16),
                _buildKeyButton(context, _rows[rowIndex][colIndex]),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildKeyButton(BuildContext context, String label) {
    final isBackspace = label == '⌫';

    return Material(
      color: Colors.transparent,
      child: Ink(
        width: 68.0,
        height: 68.0,
        decoration: BoxDecoration(
          color: isBackspace ? KkfcColors.canvasSunken : KkfcColors.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: KkfcColors.border,
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 4.0,
              offset: const Offset(0.0, 2.0),
            ),
          ],
        ),
        child: InkWell(
          key: ValueKey('checkout-keypad-$label'),
          customBorder: const CircleBorder(),
          splashColor: KkfcColors.actionTint,
          highlightColor: KkfcColors.actionTint.withValues(alpha: 0.5),
          onTap: () {
            HapticFeedback.lightImpact();
            if (isBackspace) {
              onBackspace();
            } else {
              onDigitPressed(label);
            }
          },
          onLongPress: isBackspace && onClear != null
              ? () {
                  HapticFeedback.mediumImpact();
                  onClear!();
                }
              : null,
          child: Center(
            child: isBackspace
                ? const Icon(
                    Icons.backspace_outlined,
                    size: 24.0,
                    color: KkfcColors.ink,
                  )
                : Text(
                    label,
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 26.0,
                      fontWeight: FontWeight.w600,
                      color: KkfcColors.ink,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
