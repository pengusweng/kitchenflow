import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';

/// Digital display box showing amount tendered, total, and change/balance due in light mode.
class CheckoutTenderDisplay extends StatelessWidget {
  const CheckoutTenderDisplay({
    super.key,
    required this.state,
    required this.onClear,
  });

  final CheckoutState state;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final isCash = state.selectedPaymentMethod == 'CASH';
    final hasInput = state.rawInput.isNotEmpty;
    final displayAmount = hasInput
        ? '₱ ${state.rawInput}'
        : (isCash ? '₱ 0.00' : formatPeso(state.order.totalCentavos));

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KkfcSpace.s20,
        vertical: KkfcSpace.s16,
      ),
      decoration: BoxDecoration(
        color: KkfcColors.surface,
        borderRadius: BorderRadius.circular(KkfcRadius.md),
        border: Border.all(
          color: KkfcColors.border,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8.0,
            offset: const Offset(0.0, 2.0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'AMOUNT TENDERED (${state.selectedPaymentMethod})',
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textXs,
                  fontWeight: FontWeight.w600,
                  color: KkfcColors.ink3,
                  letterSpacing: 0.8,
                ),
              ),
              if (isCash && hasInput)
                InkWell(
                  key: const ValueKey('checkout-clear-input'),
                  onTap: onClear,
                  child: const Text(
                    'Clear',
                    style: TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textXs,
                      fontWeight: FontWeight.w600,
                      color: KkfcColors.action,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: KkfcSpace.s8),
          Text(
            displayAmount,
            key: const ValueKey('checkout-tender-amount-text'),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 32.0,
              fontWeight: FontWeight.w700,
              color: hasInput ? KkfcColors.ink : KkfcColors.ink3,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: KkfcSpace.s4),
          const Divider(height: 1.0, color: KkfcColors.divider),
          const SizedBox(height: KkfcSpace.s8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total: ${formatPeso(state.order.totalCentavos)}',
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textSm,
                  color: KkfcColors.ink2,
                ),
              ),
              if (isCash) ...[
                if (state.changeCentavos > 0)
                  Text(
                    'Change: ${formatPeso(state.changeCentavos)}',
                    key: const ValueKey('checkout-change-text'),
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
                      fontWeight: FontWeight.w700,
                      color: KkfcColors.success,
                    ),
                  )
                else if (state.remainingBalanceCentavos > 0)
                  Text(
                    'Due: ${formatPeso(state.remainingBalanceCentavos)}',
                    key: const ValueKey('checkout-balance-due-text'),
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
                      fontWeight: FontWeight.w600,
                      color: KkfcColors.action,
                    ),
                  )
                else if (hasInput)
                  const Text(
                    'Exact',
                    style: TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
                      fontWeight: FontWeight.w600,
                      color: KkfcColors.ink3,
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
