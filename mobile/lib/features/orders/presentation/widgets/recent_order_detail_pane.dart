import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/providers/menu_item_brand_lookup_provider.dart';

import 'recent_order_items_list.dart';
import 'recent_order_metadata_card.dart';
import 'recent_orders_skeleton.dart';

/// Detail pane for Recent Orders, strictly aligned with the backend Orders API:
/// - Hero summary (Order code, grand total, table/pickup/platform reference)
/// - Metadata bar (Operational status, Channel, plus optional order notes / cancellation reason)
/// - Line item breakdown grouped by brand with indented modifiers and special notes
/// - Pinned financial total breakdown and Proceed to Payment CTA
class RecentOrderDetailPane extends StatelessWidget {
  const RecentOrderDetailPane({
    super.key,
    this.order,
    this.isLoading = false,
    this.onBack,
    this.onOpenDrawer,
    this.showProceedToPayment,
    this.showOutOfPaymentWindow = false,
    this.showVoidOrder = false,
    this.onVoidOrder,
    this.showCancelOrder = false,
    this.onCancelOrder,
    this.showRefundOrder = false,
    this.onRefundOrder,
    this.brandLookup = MenuItemBrandLookup.empty,
  });

  final RecentOrder? order;
  final bool isLoading;
  final VoidCallback? onBack;
  final VoidCallback? onOpenDrawer;

  /// Controls whether the Proceed to Payment CTA is displayed.
  /// Defaults to [RecentOrder.isEligibleForPayment] when omitted.
  final bool? showProceedToPayment;

  /// Controls whether the muted/disabled "Out of payment window" button is
  /// shown for unpaid orders not returned by `GET /orders/unpaid/today`.
  final bool showOutOfPaymentWindow;

  /// Controls whether the Void Order CTA is displayed (Open tab + voidable order).
  final bool showVoidOrder;

  /// Callback invoked when the user taps the Void Order button.
  final VoidCallback? onVoidOrder;

  /// Controls whether the Cancel Order CTA is displayed (Open tab + non-voidable cancellable order).
  final bool showCancelOrder;

  /// Callback invoked when the user taps the Cancel Order button.
  final VoidCallback? onCancelOrder;

  /// Controls whether the Refund Payment CTA is displayed (paid order + supervisor/superadmin).
  final bool showRefundOrder;

  /// Callback invoked when the user taps the Refund Payment button.
  final VoidCallback? onRefundOrder;

  /// Optional lookup table for grouping order items by brand.
  final MenuItemBrandLookup brandLookup;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return RecentOrderDetailSkeleton(
        onBack: onBack,
        onOpenDrawer: onOpenDrawer,
      );
    }

    if (order == null) {
      return Container(
        color: KkfcColors.surface,
        child: Column(
          children: [
            if (onOpenDrawer != null || onBack != null) ...[
              _buildActionBar(context),
              const Divider(
                height: 1.0,
                thickness: KkfcBorderWidth.thin,
                color: KkfcColors.divider,
              ),
            ],
            const Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 56.0,
                      color: KkfcColors.ink3,
                    ),
                    SizedBox(height: KkfcSpace.s12),
                    Text(
                      'Select an order to view details',
                      style: TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textBase,
                        color: KkfcColors.ink3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final ord = order!;
    final isCompact = MediaQuery.sizeOf(context).width < 600.0;
    final horizontalPadding = isCompact ? KkfcSpace.s16 : KkfcSpace.s24;

    return Container(
      decoration: BoxDecoration(
        color: KkfcColors.surface,
        border: const Border(
          left: BorderSide(color: KkfcColors.divider, width: 1.0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16.0,
            offset: const Offset(-2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // 1. Action Bar (shown when burger drawer or mobile Back is available)
          if (onOpenDrawer != null || onBack != null) ...[
            _buildActionBar(context),
            const Divider(
              height: 1.0,
              thickness: KkfcBorderWidth.thin,
              color: KkfcColors.divider,
            ),
          ],

          // 2. Scrollable Body
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: isCompact ? KkfcSpace.s20 : KkfcSpace.s24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order Hero Header
                  _buildHeroHeader(ord, isCompact: isCompact),

                  const SizedBox(height: KkfcSpace.s20),

                  // Metadata Bar (Status & Channel)
                  RecentOrderMetadataCard(order: ord),

                  const SizedBox(height: KkfcSpace.s24),

                  const Divider(
                    height: 1.0,
                    thickness: KkfcBorderWidth.thin,
                    color: KkfcColors.divider,
                  ),

                  const SizedBox(height: KkfcSpace.s20),

                  // Line Items Breakdown
                  if (!ord.hasLoadedDetails) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: KkfcSpace.s24),
                      child: Center(
                        child: SizedBox(
                          width: 24.0,
                          height: 24.0,
                          child: CircularProgressIndicator(strokeWidth: 2.0),
                        ),
                      ),
                    ),
                  ] else if (ord.items.isEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: KkfcSpace.s16),
                      child: Center(
                        child: Text(
                          'No items in this order',
                          style: TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textSm,
                            color: KkfcColors.ink3,
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    RecentOrderItemsList(
                      items: ord.items,
                      brandLookup: brandLookup,
                      fallbackBrandName: ord.brandName,
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 3. Pinned Bottom Footer (Financial Summary + Proceed to Payment CTA)
          _buildPinnedFooter(context, ord),
        ],
      ),
    );
  }

  Widget _buildPinnedFooter(BuildContext context, RecentOrder ord) {
    final canProceedToPayment =
        showProceedToPayment ??
        (!showOutOfPaymentWindow && ord.isEligibleForPayment);

    Widget? destructiveAction;
    if (showVoidOrder && onVoidOrder != null) {
      destructiveAction = OutlinedButton.icon(
        key: const ValueKey('order-detail-void-button'),
        onPressed: onVoidOrder,
        style: OutlinedButton.styleFrom(
          backgroundColor: KkfcColors.dangerBg,
          foregroundColor: KkfcColors.danger,
          side: const BorderSide(
            color: KkfcColors.dangerBorder,
            width: KkfcBorderWidth.thin,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: KkfcSpace.s12,
            vertical: KkfcSpace.s16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KkfcRadius.md),
          ),
        ),
        icon: const Icon(Icons.block_outlined, size: 20.0),
        label: const Text(
          'Void Order',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: KkfcTextSizes.textBase,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    } else if (showCancelOrder && onCancelOrder != null) {
      destructiveAction = OutlinedButton.icon(
        key: const ValueKey('order-detail-cancel-button'),
        onPressed: onCancelOrder,
        style: OutlinedButton.styleFrom(
          backgroundColor: KkfcColors.dangerBg,
          foregroundColor: KkfcColors.danger,
          side: const BorderSide(
            color: KkfcColors.dangerBorder,
            width: KkfcBorderWidth.thin,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: KkfcSpace.s12,
            vertical: KkfcSpace.s16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KkfcRadius.md),
          ),
        ),
        icon: const Icon(Icons.cancel_outlined, size: 20.0),
        label: const Text(
          'Cancel Order',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: KkfcTextSizes.textBase,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    Widget? paymentAction;
    if (canProceedToPayment) {
      paymentAction = ElevatedButton.icon(
        key: const ValueKey('order-detail-checkout-button'),
        onPressed: () {
          context.push(AppRoutes.checkout, extra: ord);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: KkfcColors.action,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: KkfcSpace.s12,
            vertical: KkfcSpace.s16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KkfcRadius.md),
          ),
          elevation: 2.0,
        ),
        icon: const Icon(Icons.point_of_sale_outlined, size: 20.0),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Proceed to Payment (${formatPeso(ord.totalCentavos)})',
            maxLines: 1,
            style: const TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: KkfcTextSizes.textBase,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    } else if (showOutOfPaymentWindow) {
      paymentAction = OutlinedButton.icon(
        key: const ValueKey('order-detail-out-of-payment-window-button'),
        onPressed: null,
        style: OutlinedButton.styleFrom(
          backgroundColor: KkfcColors.canvasSunken,
          disabledBackgroundColor: KkfcColors.canvasSunken,
          disabledForegroundColor: KkfcColors.ink3,
          side: const BorderSide(
            color: KkfcColors.border,
            width: KkfcBorderWidth.thin,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: KkfcSpace.s12,
            vertical: KkfcSpace.s16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KkfcRadius.md),
          ),
        ),
        icon: const Icon(Icons.schedule_outlined, size: 18.0),
        label: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Out of payment window',
            maxLines: 1,
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: KkfcTextSizes.textBase,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final openRowButtons = <Widget>[?destructiveAction, ?paymentAction];

    return Container(
      key: const ValueKey('order-detail-pinned-footer'),
      decoration: const BoxDecoration(
        color: KkfcColors.surfaceSubtle,
        border: Border(
          top: BorderSide(
            color: KkfcColors.divider,
            width: KkfcBorderWidth.thin,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 600.0
                ? KkfcSpace.s16
                : KkfcSpace.s24,
            KkfcSpace.s20,
            MediaQuery.sizeOf(context).width < 600.0
                ? KkfcSpace.s16
                : KkfcSpace.s24,
            KkfcSpace.s24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Financial Total Breakdown
              _buildFinancialSummary(ord),

              // Open-tab actions: Void/Cancel beside Proceed to Payment or Out of payment window
              if (openRowButtons.isNotEmpty) ...[
                const SizedBox(height: KkfcSpace.s16),
                Row(
                  children: [
                    for (var i = 0; i < openRowButtons.length; i++) ...[
                      if (i > 0) const SizedBox(width: KkfcSpace.s12),
                      Expanded(child: openRowButtons[i]),
                    ],
                  ],
                ),
              ],

              // Refund Payment CTA (Closed tab, paid orders)
              if (showRefundOrder && onRefundOrder != null) ...[
                const SizedBox(height: KkfcSpace.s16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('order-detail-refund-button'),
                    onPressed: onRefundOrder,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: KkfcColors.dangerBg,
                      foregroundColor: KkfcColors.danger,
                      side: const BorderSide(
                        color: KkfcColors.dangerBorder,
                        width: KkfcBorderWidth.thin,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: KkfcSpace.s16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(KkfcRadius.md),
                      ),
                    ),
                    icon: const Icon(Icons.undo_rounded, size: 20.0),
                    label: const Text(
                      'Refund Payment',
                      style: TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textBase,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionBar(BuildContext context) {
    return Container(
      color: KkfcColors.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: KkfcSpace.s12,
        vertical: KkfcSpace.s8,
      ),
      child: Row(
        children: [
          if (onOpenDrawer != null)
            TextButton.icon(
              key: const ValueKey('recent-orders-drawer-button'),
              onPressed: onOpenDrawer,
              icon: const Icon(
                Icons.receipt_long_outlined,
                color: KkfcColors.ink,
                size: 20.0,
              ),
              label: const Text(
                'Order list',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textSm,
                  fontWeight: FontWeight.w600,
                  color: KkfcColors.ink,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: KkfcColors.ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: KkfcSpace.s12,
                  vertical: KkfcSpace.s8,
                ),
              ),
            ),
          if (onOpenDrawer == null && onBack != null)
            IconButton(
              icon: const Icon(Icons.arrow_back, color: KkfcColors.ink),
              tooltip: 'Back to list',
              onPressed: onBack,
            ),
        ],
      ),
    );
  }

  Widget _buildHeroHeader(RecentOrder order, {bool isCompact = false}) {
    final titleFontSize = isCompact ? 22.0 : 26.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left: Order Code & Subtitle
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Order ${order.orderCode}',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: titleFontSize,
                  fontWeight: FontWeight.w700,
                  color: KkfcColors.ink,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: KkfcSpace.s4),
              Text(
                order.tableOrPickup,
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textBase,
                  fontWeight: FontWeight.w500,
                  color: KkfcColors.ink3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: KkfcSpace.s12),

        // Right: Grand Total
        Text(
          formatPeso(order.totalCentavos),
          style: TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: titleFontSize,
            fontWeight: FontWeight.w700,
            color: KkfcColors.ink,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildFinancialSummary(RecentOrder order) {
    final subtotal = order.subtotalCentavos;
    final vatExempt = order.vatExemptCentavos ?? 0;
    final discount = order.discountAmountCentavos ?? 0;
    final hasDiscountBreakdown = vatExempt > 0 || discount > 0;
    final showSubtotal = subtotal != null && hasDiscountBreakdown;

    final discountLabel = switch (order.discountType?.toUpperCase()) {
      'SENIOR_CITIZEN' => 'Discount (Senior Citizen):',
      'PWD' => 'Discount (PWD):',
      _ => 'Discount:',
    };

    return Column(
      children: [
        if (showSubtotal) ...[
          _buildReceiptRow(
            label: 'Subtotal:',
            value: formatPeso(subtotal),
            isBold: false,
          ),
          const SizedBox(height: KkfcSpace.s8),
        ],
        if (vatExempt > 0) ...[
          _buildReceiptRow(
            label: 'VAT Exempt (12%):',
            value: '-${formatPeso(vatExempt)}',
            isBold: false,
            isDiscount: true,
          ),
          const SizedBox(height: KkfcSpace.s8),
        ],
        if (discount > 0) ...[
          _buildReceiptRow(
            label: discountLabel,
            value: '-${formatPeso(discount)}',
            isBold: false,
            isDiscount: true,
          ),
          const SizedBox(height: KkfcSpace.s8),
        ],
        _buildReceiptRow(
          label: 'Total:',
          value: formatPeso(order.totalCentavos),
          isBold: true,
          fontSize: KkfcTextSizes.textLg,
        ),
      ],
    );
  }

  Widget _buildReceiptRow({
    required String label,
    required String value,
    bool isBold = false,
    bool isDiscount = false,
    double fontSize = KkfcTextSizes.textBase,
  }) {
    final labelColor = isDiscount
        ? KkfcColors.success
        : (isBold ? KkfcColors.ink : KkfcColors.ink2);
    final valueColor = isDiscount ? KkfcColors.success : KkfcColors.ink;

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: labelColor,
            ),
          ),
        ),
        const SizedBox(width: KkfcSpace.s24),
        SizedBox(
          width: 100.0,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
