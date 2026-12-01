import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_discount_dialog.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_numeric_keypad.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_tender_display.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/shared/widgets/kkfc_text_field.dart';

/// Right pane of the Checkout screen providing calculator tender controls,
/// quick cash denomination buttons, payment method selection, card/e-wallet
/// payment reference entry, and completion CTA in light mode.
class CheckoutKeypadPane extends ConsumerStatefulWidget {
  const CheckoutKeypadPane({
    super.key,
    required this.order,
    required this.onPaymentSuccess,
  });

  final RecentOrder order;
  final VoidCallback onPaymentSuccess;

  @override
  ConsumerState<CheckoutKeypadPane> createState() => _CheckoutKeypadPaneState();
}

class _CheckoutKeypadPaneState extends ConsumerState<CheckoutKeypadPane> {
  static const _quickDenominations = [50, 100, 200, 500, 1000];

  late final TextEditingController _referenceController;
  late final FocusNode _referenceFocusNode;

  @override
  void initState() {
    super.initState();
    _referenceController = TextEditingController();
    _referenceFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _referenceController.dispose();
    _referenceFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(checkoutProvider(widget.order));
    final notifier = ref.read(checkoutProvider(widget.order).notifier);

    ref.listen<String>(
      checkoutProvider(widget.order).select((s) => s.selectedPaymentMethod),
      (previous, next) {
        if (previous != next) {
          _referenceController.clear();
        }
      },
    );

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isCash = !state.requiresPaymentReference;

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

          // 2. Tender Controls (Cash Keypad + Bills vs Card/E-Wallet Reference)
          Expanded(
            child: AnimatedSwitcher(
              duration: reduceMotion ? Duration.zero : KkfcMotion.durScreen,
              reverseDuration:
                  reduceMotion ? Duration.zero : KkfcMotion.durExit,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                if (reduceMotion) return child;
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.0, 0.03),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: isCash
                  ? Column(
                      key: const ValueKey('checkout-cash-controls'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                        _buildQuickDenominations(state, notifier),
                      ],
                    )
                  : _buildPaymentReferenceSection(
                      key: ValueKey(
                        'checkout-reference-section-${state.selectedPaymentMethod}',
                      ),
                      state: state,
                      notifier: notifier,
                    ),
            ),
          ),

          const SizedBox(height: KkfcSpace.s16),

          // 3. Payment Method Action Grid (Cash, Card, E-Wallet)
          _buildPaymentMethodGrid(state, notifier),

          // 4. Inline Backend Error Banner (when payment fails)
          _buildErrorBanner(
            context: context,
            errorMessage: state.errorMessage,
            onDismiss: notifier.clearError,
            reduceMotion: reduceMotion,
          ),

          const SizedBox(height: KkfcSpace.s16),

          // 5. Complete Payment CTA
          _buildCompleteButton(context, state, notifier),
        ],
      ),
    );
  }

  Widget _buildErrorBanner({
    required BuildContext context,
    required String? errorMessage,
    required VoidCallback onDismiss,
    required bool reduceMotion,
  }) {
    final trimmed = errorMessage?.trim();
    final hasError = trimmed != null && trimmed.isNotEmpty;

    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : KkfcMotion.durMicro,
      reverseDuration: reduceMotion ? Duration.zero : KkfcMotion.durExit,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: hasError
          ? Padding(
              key: ValueKey('checkout-error-$trimmed'),
              padding: const EdgeInsets.only(top: KkfcSpace.s12),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  key: const ValueKey('checkout-error-banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: KkfcSpace.s12,
                    vertical: KkfcSpace.s8,
                  ),
                  decoration: BoxDecoration(
                    color: KkfcColors.dangerBg,
                    borderRadius: BorderRadius.circular(KkfcRadius.sm),
                    border: Border.all(
                      color: KkfcColors.dangerBorder,
                      width: KkfcBorderWidth.thin,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: KkfcColors.danger,
                        size: 18.0,
                      ),
                      const SizedBox(width: KkfcSpace.s8),
                      Expanded(
                        child: Text(
                          trimmed,
                          key: const ValueKey('checkout-error-message-text'),
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textSm,
                            fontWeight: FontWeight.w600,
                            color: KkfcColors.danger,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('checkout-error-dismiss-button'),
                        tooltip: 'Dismiss error',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28.0,
                          minHeight: 28.0,
                        ),
                        icon: const Icon(
                          Icons.close,
                          size: 16.0,
                          color: KkfcColors.danger,
                        ),
                        onPressed: onDismiss,
                      ),
                    ],
                  ),
                ),
              ),
            )
          : const SizedBox.shrink(key: ValueKey('checkout-error-empty')),
    );
  }

  Widget _buildPaymentReferenceSection({
    required Key key,
    required CheckoutState state,
    required CheckoutNotifier notifier,
  }) {
    final isCard = state.selectedPaymentMethod == 'CARD';
    final methodLabel = isCard ? 'Card' : 'E-Wallet';
    final methodIcon = isCard
        ? Icons.credit_card_outlined
        : Icons.account_balance_wallet_outlined;
    final hintText = isCard
        ? 'e.g. Approval code or terminal ref'
        : 'e.g. GCash / Maya reference number';
    final hasReference = (state.paymentReference ?? '').isNotEmpty;

    return Center(
      key: key,
      child: SingleChildScrollView(
        child: Container(
          key: const ValueKey('checkout-payment-reference-card'),
          constraints: const BoxConstraints(maxWidth: 460.0),
          padding: const EdgeInsets.all(KkfcSpace.s20),
          decoration: BoxDecoration(
            color: KkfcColors.surface,
            borderRadius: BorderRadius.circular(KkfcRadius.md),
            border: Border.all(color: KkfcColors.border, width: 1.0),
            boxShadow: KkfcElevation.shadow1,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40.0,
                    height: 40.0,
                    decoration: BoxDecoration(
                      color: KkfcColors.actionTint,
                      borderRadius: BorderRadius.circular(KkfcRadius.sm),
                    ),
                    child: Icon(
                      methodIcon,
                      color: KkfcColors.action,
                      size: 22.0,
                    ),
                  ),
                  const SizedBox(width: KkfcSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$methodLabel Payment Reference',
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textBase,
                            fontWeight: FontWeight.w700,
                            color: KkfcColors.ink,
                          ),
                        ),
                        const SizedBox(height: KkfcSpace.s2),
                        Text(
                          'Exact charge of ${formatPeso(state.order.totalCentavos)}',
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textXs,
                            fontWeight: FontWeight.w500,
                            color: KkfcColors.ink3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: KkfcSpace.s20),
              KkfcTextField.standard(
                key: const ValueKey('checkout-payment-reference-input'),
                label: 'Reference Number',
                controller: _referenceController,
                focusNode: _referenceFocusNode,
                hint: hintText,
                helperText: 'Required to record $methodLabel payment',
                enabled: !state.isProcessing && !state.isSuccessful,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(255),
                ],
                onChanged: notifier.setPaymentReference,
                onSubmitted: (_) async {
                  if (state.canSubmit && !state.isProcessing) {
                    final ok = await notifier.processPayment();
                    if (ok) {
                      widget.onPaymentSuccess();
                    }
                  }
                },
                suffix: hasReference
                    ? IconButton(
                        key: const ValueKey('checkout-payment-reference-clear'),
                        tooltip: 'Clear reference',
                        icon: const Icon(
                          Icons.close,
                          size: 18.0,
                          color: KkfcColors.ink3,
                        ),
                        onPressed: () {
                          _referenceController.clear();
                          notifier.setPaymentReference('');
                        },
                      )
                    : null,
              ),
              const SizedBox(height: KkfcSpace.s16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Senior / PWD Discount',
                      style: TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textSm,
                        fontWeight: FontWeight.w500,
                        color: KkfcColors.ink2,
                      ),
                    ),
                  ),
                  const SizedBox(width: KkfcSpace.s12),
                  _buildDiscountChip(
                    discountApplied: state.hasDiscount,
                    isPersisted: state.isDiscountPersisted,
                    appliedType: state.appliedDiscountType,
                    enabled:
                        !state.isDiscountPersisted &&
                        !state.isProcessing &&
                        !state.isSuccessful,
                    onTap: () => _openDiscountDialog(state, notifier),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDiscountDialog(
    CheckoutState state,
    CheckoutNotifier notifier,
  ) async {
    final subtotalCentavos =
        state.order.subtotalCentavos ?? state.order.totalCentavos;
    await CheckoutDiscountDialog.show(
      context,
      subtotalCentavos: subtotalCentavos,
      hasExistingDiscount: state.hasDiscount,
      initialDiscountType: state.appliedDiscountType,
      initialIdNumber: state.appliedDiscountIdNumber,
      initialHolderName: state.appliedDiscountHolderName,
      onApply: ({
        required discountType,
        required idNumber,
        required holderName,
      }) =>
          notifier.applyDiscount(
            discountType: discountType,
            idNumber: idNumber,
            holderName: holderName,
          ),
      onRemove: state.hasDiscount && !state.isDiscountPersisted
          ? notifier.removeDiscount
          : null,
    );
  }

  Widget _buildQuickDenominations(
    CheckoutState state,
    CheckoutNotifier notifier,
  ) {
    final discountApplied = state.hasDiscount;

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
          // Discount button next to quick cash denominations
          // Stays interactive to change/remove while staged locally before payment
          _buildDiscountChip(
            discountApplied: discountApplied,
            isPersisted: state.isDiscountPersisted,
            appliedType: state.appliedDiscountType,
            enabled:
                !state.isDiscountPersisted &&
                !state.isProcessing &&
                !state.isSuccessful,
            onTap: () => _openDiscountDialog(state, notifier),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountChip({
    required bool discountApplied,
    required bool isPersisted,
    CheckoutDiscountType? appliedType,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final bgColor =
        discountApplied ? KkfcColors.successBg : KkfcColors.actionTint;
    final borderColor =
        discountApplied ? KkfcColors.successBorder : KkfcColors.action;
    final fgColor =
        discountApplied ? KkfcColors.success : KkfcColors.actionInk;
    final chipText = discountApplied
        ? switch (appliedType) {
            CheckoutDiscountType.seniorCitizen => 'SC Discount',
            CheckoutDiscountType.pwd => 'PWD Discount',
            null => 'Discounted',
          }
        : 'Discount';

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(KkfcRadius.sm),
          border: Border.all(color: borderColor, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4.0,
              offset: const Offset(0.0, 1.0),
            ),
          ],
        ),
        child: InkWell(
          key: const ValueKey('checkout-discount-button'),
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(KkfcRadius.sm),
          splashColor: KkfcColors.actionTint,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KkfcSpace.s16,
              vertical: KkfcSpace.s8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  discountApplied
                      ? (isPersisted
                            ? Icons.check_circle_outline
                            : Icons.edit_outlined)
                      : Icons.local_offer_outlined,
                  size: 16.0,
                  color: fgColor,
                ),
                const SizedBox(width: KkfcSpace.s4),
                Text(
                  chipText,
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textSm,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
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
                widget.onPaymentSuccess();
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
