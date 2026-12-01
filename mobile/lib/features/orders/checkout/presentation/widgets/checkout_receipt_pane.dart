import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// Left pane of the Checkout screen displaying the order breakdown,
/// line items with modifiers and special notes, and the financial summary.
class CheckoutReceiptPane extends StatelessWidget {
  const CheckoutReceiptPane({
    super.key,
    required this.order,
    this.vatExemptCentavos,
    this.appliedDiscountLabel,
    this.onBack,
  });

  final RecentOrder order;
  final int? vatExemptCentavos;
  final String? appliedDiscountLabel;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('checkout-receipt-pane'),
      color: KkfcColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Navy POS Header Banner with Signature Waves
          _buildHeaderBanner(context),

          // 2. Scrollable Line Items List
          Expanded(
            child: ListView.separated(
              key: const ValueKey('checkout-receipt-items-list'),
              padding: const EdgeInsets.symmetric(
                horizontal: KkfcSpace.s20,
                vertical: KkfcSpace.s16,
              ),
              itemCount: order.items.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(height: KkfcSpace.s16),
              itemBuilder: (context, index) {
                final item = order.items[index];
                return _buildReceiptItem(item, index);
              },
            ),
          ),

          // 3. Bottom Financial Summary Breakdown
          _buildFinancialSummary(context),
        ],
      ),
    );
  }

  Widget _buildHeaderBanner(BuildContext context) {
    final title = order.orderCode.isNotEmpty
        ? (order.orderCode.startsWith('Order')
            ? order.orderCode
            : 'Order ${order.orderCode}')
        : 'Order ${order.ticketNumber}';

    final channel = order.tableOrPickup.isNotEmpty
        ? order.tableOrPickup
        : (order.channel.isNotEmpty ? order.channel : 'Pick Up');

    return Container(
      color: KkfcColors.shell, // Signature KKFC Navy Blue banner
      child: Stack(
        children: [
          // Decorative copper wave accents on navy header
          const Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            child: KkfcHeaderWaves(width: 220.0),
          ),
          Padding(
            padding: const EdgeInsets.all(KkfcSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top bar: Back action
                InkWell(
                  key: const ValueKey('checkout-back-button'),
                  onTap: () {
                    if (onBack != null) {
                      onBack!();
                    } else {
                      Navigator.of(context).maybePop();
                    }
                  },
                  borderRadius: BorderRadius.circular(KkfcRadius.sm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: KkfcSpace.s4,
                      vertical: KkfcSpace.s4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: 20.0,
                        ),
                        SizedBox(width: KkfcSpace.s8),
                        Text(
                          'Recent orders',
                          style: TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textSm,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: KkfcSpace.s12),

                // Order Title & Channel
                Center(
                  child: Column(
                    children: [
                      Text(
                        '$title',
                        key: const ValueKey('checkout-order-title'),
                        style: const TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: 22.0,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: KkfcSpace.s4),
                      Text(
                        channel,
                        key: const ValueKey('checkout-service-channel'),
                        style: const TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: KkfcTextSizes.textSm,
                          fontWeight: FontWeight.w500,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptItem(RecentOrderItem item, int index) {
    final unitPrice = item.unitPriceCentavos + item.modifierPriceCentavos;
    final itemPriceFormatted =
        '${item.quantity} x ${(unitPrice / 100).toStringAsFixed(2)}';

    return Column(
      key: ValueKey('checkout-receipt-item-$index'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Name & Quantity x Unit Price
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                item.name,
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textBase,
                  fontWeight: FontWeight.w600,
                  color: KkfcColors.ink,
                ),
              ),
            ),
            const SizedBox(width: KkfcSpace.s12),
            Text(
              itemPriceFormatted,
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textBase,
                fontWeight: FontWeight.w500,
                color: KkfcColors.ink,
              ),
            ),
          ],
        ),

        // Modifiers (indented with hyphen)
        for (final modifier in item.modifiers) ...[
          const SizedBox(height: KkfcSpace.s4),
          Padding(
            padding: const EdgeInsets.only(left: KkfcSpace.s12),
            child: Text(
              '- $modifier',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textSm,
                fontWeight: FontWeight.w400,
                color: KkfcColors.ink3,
              ),
            ),
          ),
        ],

        // Notes (indented with asterisk)
        for (final note in item.notes) ...[
          const SizedBox(height: KkfcSpace.s4),
          Padding(
            padding: const EdgeInsets.only(left: KkfcSpace.s12),
            child: Text(
              '* $note',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textSm,
                fontWeight: FontWeight.w500,
                color: KkfcColors.actionInk,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFinancialSummary(BuildContext context) {
    final subtotalCentavos = order.subtotalCentavos ?? order.totalCentavos;
    final discountCentavos = order.discountAmountCentavos ?? 0;

    return Container(
      decoration: const BoxDecoration(
        color: KkfcColors.surfaceSubtle,
        border: Border(
          top: BorderSide(color: KkfcColors.divider, width: 1.0),
        ),
      ),
      padding: const EdgeInsets.all(KkfcSpace.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Subtotal Row
          _buildSummaryRow(
            label: 'Subtotal:',
            amount: (subtotalCentavos / 100).toStringAsFixed(2),
            key: const ValueKey('checkout-subtotal-text'),
          ),

          // VAT Exempt Row (if applicable)
          if (vatExemptCentavos != null && vatExemptCentavos! > 0) ...[
            const SizedBox(height: KkfcSpace.s8),
            _buildSummaryRow(
              label: 'VAT Exempt (12%):',
              amount: '-${(vatExemptCentavos! / 100).toStringAsFixed(2)}',
              key: const ValueKey('checkout-vat-exempt-text'),
              isDiscount: true,
            ),
          ],

          // Discount Row (if applicable)
          if (discountCentavos > 0) ...[
            const SizedBox(height: KkfcSpace.s8),
            _buildSummaryRow(
              label: appliedDiscountLabel != null
                  ? 'Discount ($appliedDiscountLabel):'
                  : 'Discount:',
              amount: '-${(discountCentavos / 100).toStringAsFixed(2)}',
              key: const ValueKey('checkout-discount-text'),
              isDiscount: true,
            ),
          ],

          const SizedBox(height: KkfcSpace.s8),

          // Total Row
          _buildSummaryRow(
            label: 'Total:',
            amount: (order.totalCentavos / 100).toStringAsFixed(2),
            key: const ValueKey('checkout-total-text'),
            isBold: true,
          ),

          const SizedBox(height: KkfcSpace.s16),

          // Amount Due Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Amount Due:',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 18.0,
                  fontWeight: FontWeight.w700,
                  color: KkfcColors.ink,
                ),
              ),
              Text(
                (order.totalCentavos / 100).toStringAsFixed(2),
                key: const ValueKey('checkout-amount-due-text'),
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 20.0,
                  fontWeight: FontWeight.w700,
                  color: KkfcColors.ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required String amount,
    Key? key,
    bool isBold = false,
    bool isDiscount = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: KkfcTextSizes.textSm,
              fontWeight: isBold ? FontWeight.w600 : FontWeight.w400,
              color: isDiscount ? KkfcColors.success : KkfcColors.ink2,
            ),
          ),
        ),
        const SizedBox(width: KkfcSpace.s8),
        Text(
          amount,
          key: key,
          style: TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: KkfcTextSizes.textSm,
            fontWeight: isBold ? FontWeight.w600 : FontWeight.w500,
            color: isDiscount ? KkfcColors.success : KkfcColors.ink,
          ),
        ),
      ],
    );
  }
}
