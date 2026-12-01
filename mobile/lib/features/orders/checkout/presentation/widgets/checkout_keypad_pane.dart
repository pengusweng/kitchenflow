import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_numeric_keypad.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_tender_display.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

/// Right pane of the Checkout screen providing calculator tender controls,
/// quick cash denomination buttons, payment method selection, and completion CTA in light mode.
class CheckoutKeypadPane extends ConsumerWidget {
  const CheckoutKeypadPane({
    super.key,
    required this.order,
    required this.onPaymentSuccess,
  });

  final RecentOrder order;
  final VoidCallback onPaymentSuccess;

  static const _quickDenominations = [50, 100, 200, 500, 1000];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(checkoutProvider(order));
    final notifier = ref.read(checkoutProvider(order).notifier);

    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.symmetric(
        horizontal: KkfcSpace.s24,
        vertical: KkfcSpace.s20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Tender Display Screen
          CheckoutTenderDisplay(
            state: state,
            onClear: notifier.clearInput,
          ),

          const SizedBox(height: KkfcSpace.s16),

          // 2. Numeric Keypad
          Expanded(
            child: Center(
              child: CheckoutNumericKeypad(
                onDigitPressed: notifier.pressDigit,
                onBackspace: notifier.pressBackspace,
                onClear: notifier.clearInput,
              ),
            ),
          ),

          const SizedBox(height: KkfcSpace.s16),

          // 3. Quick Denomination Buttons (Philippine Peso bills)
          _buildQuickDenominations(state, notifier),

          const SizedBox(height: KkfcSpace.s16),

          // 4. Payment Method Action Grid (Cash, Card, E-Wallet)
          _buildPaymentMethodGrid(state, notifier),

          const SizedBox(height: KkfcSpace.s16),

          // 5. Complete Payment CTA
          _buildCompleteButton(context, state, notifier),
        ],
      ),
    );
  }

  Widget _buildQuickDenominations(
    CheckoutState state,
    CheckoutNotifier notifier,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Exact amount button
          _buildPresetChip(
            key: const ValueKey('checkout-denom-exact'),
            label: 'Exact',
            onTap: notifier.setExact,
          ),
          const SizedBox(width: KkfcSpace.s8),
          for (final denom in _quickDenominations) ...[
            _buildPresetChip(
              key: ValueKey('checkout-denom-$denom'),
              label: '₱$denom',
              onTap: () => notifier.setPresetAmount(denom),
            ),
            const SizedBox(width: KkfcSpace.s8),
          ],
        ],
      ),
    );
  }

  Widget _buildPresetChip({
    Key? key,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: KkfcColors.surface,
          borderRadius: BorderRadius.circular(KkfcRadius.sm),
          border: Border.all(color: KkfcColors.border, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4.0,
              offset: const Offset(0.0, 1.0),
            ),
          ],
        ),
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(KkfcRadius.sm),
          splashColor: KkfcColors.actionTint,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KkfcSpace.s16,
              vertical: KkfcSpace.s8,
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textSm,
                fontWeight: FontWeight.w600,
                color: KkfcColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentMethodGrid(
    CheckoutState state,
    CheckoutNotifier notifier,
  ) {
    const methods = [
      ('CASH', 'Cash', Icons.payments_outlined),
      ('CARD', 'Card', Icons.credit_card_outlined),
      ('E_WALLET', 'E-Wallet', Icons.account_balance_wallet_outlined),
    ];

    return Row(
      children: [
        for (var i = 0; i < methods.length; i++) ...[
          if (i > 0) const SizedBox(width: KkfcSpace.s8),
          Expanded(
            child: _buildMethodButton(
              key: ValueKey('checkout-method-${methods[i].$1.toLowerCase()}'),
              label: methods[i].$2,
              icon: methods[i].$3,
              isSelected: state.selectedPaymentMethod == methods[i].$1,
              onTap: () => notifier.setPaymentMethod(methods[i].$1),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMethodButton({
    Key? key,
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: isSelected ? KkfcColors.action : KkfcColors.surface,
          borderRadius: BorderRadius.circular(KkfcRadius.md),
          border: Border.all(
            color: isSelected ? KkfcColors.actionHover : KkfcColors.border,
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? KkfcColors.action.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: isSelected ? 8.0 : 4.0,
              offset: const Offset(0.0, 2.0),
            ),
          ],
        ),
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(KkfcRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: KkfcSpace.s12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 22.0,
                  color: isSelected ? Colors.white : KkfcColors.ink2,
                ),
                const SizedBox(height: KkfcSpace.s4),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textXs,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : KkfcColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompleteButton(
    BuildContext context,
    CheckoutState state,
    CheckoutNotifier notifier,
  ) {
    final canSubmit = state.canSubmit;
    final isProcessing = state.isProcessing;

    return ElevatedButton(
      key: const ValueKey('checkout-submit-payment-button'),
      onPressed: canSubmit && !isProcessing
          ? () async {
              final ok = await notifier.processPayment();
              if (ok) {
                onPaymentSuccess();
              }
            }
          : null,
      style: ElevatedButton.styleFrom(
        backgroundColor: KkfcColors.action,
        disabledBackgroundColor: KkfcColors.border,
        foregroundColor: Colors.white,
        disabledForegroundColor: KkfcColors.ink3,
        elevation: canSubmit ? 4.0 : 0.0,
        padding: const EdgeInsets.symmetric(vertical: KkfcSpace.s16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KkfcRadius.md),
        ),
      ),
      child: isProcessing
          ? const SizedBox(
              width: 22.0,
              height: 22.0,
              child: CircularProgressIndicator(
                strokeWidth: 2.0,
                color: Colors.white,
              ),
            )
          : Text(
              state.selectedPaymentMethod == 'CASH'
                  ? 'Complete Cash Tender'
                  : 'Charge ${formatPeso(state.order.totalCentavos)}',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textBase,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
    );
  }
}
