import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_keypad_pane.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_receipt_pane.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// Checkout and tender screen matching commercial POS terminals.
///
/// Features:
/// - Split-screen responsive layout: 2-pane on tablet/desktop, tabbed on mobile
/// - Left pane: itemized receipt, modifiers, notes, subtotal, and amount due
/// - Right pane: tactile numeric keypad, tender screen, quick peso bills, payment methods
/// - Payment completion dialog with order status refresh
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({
    super.key,
    this.order,
    this.onBack,
  });

  final RecentOrder? order;
  final VoidCallback? onBack;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final RecentOrder _effectiveOrder;
  Animation<double>? _routeAnimation;
  CurvedAnimation? _keypadCurve;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: 1);
    _effectiveOrder = widget.order ?? _createFallbackSampleOrder();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeAnimation = ModalRoute.of(context)?.animation;
    if (routeAnimation != _routeAnimation) {
      _keypadCurve?.dispose();
      _routeAnimation = routeAnimation;
      _keypadCurve = routeAnimation == null
          ? null
          : CurvedAnimation(
              parent: routeAnimation,
              curve: const Interval(0.12, 1.0, curve: Curves.easeOutCubic),
              reverseCurve: const Interval(0.0, 0.82, curve: Curves.easeInCubic),
            );
    }
  }

  @override
  void dispose() {
    _keypadCurve?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _handlePaymentSuccess() {
    // Invalidate order providers so the order transitions to closed in the cache
    ref.invalidate(recentOrdersProvider);

    final state = ref.read(checkoutProvider(_effectiveOrder));
    final changeCentavos = state.changeCentavos;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KkfcRadius.lg),
          ),
          backgroundColor: KkfcColors.surface,
          title: Row(
            children: const [
              Icon(Icons.check_circle, color: KkfcColors.success, size: 28.0),
              SizedBox(width: KkfcSpace.s12),
              Text(
                'Payment Complete',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontWeight: FontWeight.w700,
                  fontSize: KkfcTextSizes.textLg,
                  color: KkfcColors.ink,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Order: ${_effectiveOrder.orderCode.isNotEmpty ? _effectiveOrder.orderCode : _effectiveOrder.ticketNumber}',
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontWeight: FontWeight.w600,
                  color: KkfcColors.ink,
                ),
              ),
              const SizedBox(height: KkfcSpace.s8),
              Text(
                'Total Paid: ${formatPeso(state.order.totalCentavos)} (${state.selectedPaymentMethod})',
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  color: KkfcColors.ink2,
                ),
              ),
              if (changeCentavos > 0) ...[
                const SizedBox(height: KkfcSpace.s8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: KkfcSpace.s12,
                    vertical: KkfcSpace.s8,
                  ),
                  decoration: BoxDecoration(
                    color: KkfcColors.successBg,
                    borderRadius: BorderRadius.circular(KkfcRadius.sm),
                    border: Border.all(color: KkfcColors.successBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Change Due:',
                        style: TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontWeight: FontWeight.w600,
                          color: KkfcColors.success,
                        ),
                      ),
                      Text(
                        formatPeso(changeCentavos),
                        style: const TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontWeight: FontWeight.w700,
                          fontSize: KkfcTextSizes.textBase,
                          color: KkfcColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              key: const ValueKey('checkout-dialog-done-button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: KkfcColors.action,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (widget.onBack != null) {
                  widget.onBack!();
                } else if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.orders);
                }
              },
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildChoreographedKeypadPane(BuildContext context, Widget child) {
    final keypadCurve = _keypadCurve;
    if (MediaQuery.disableAnimationsOf(context) || keypadCurve == null) {
      return child;
    }

    // Trails the receipt pane by a beat on entrance and leads slightly on exit,
    // staying 1:1 synced with push, pop, and interactive back gestures.
    return FadeTransition(
      opacity: keypadCurve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.035, 0.0),
          end: Offset.zero,
        ).animate(keypadCurve),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final checkoutState = ref.watch(checkoutProvider(_effectiveOrder));
    final displayOrder = checkoutState.order;

    return Scaffold(
      backgroundColor: KkfcColors.canvas,
      body: SafeArea(
        child: Stack(
          children: [
            // Background wave accents across the screen
            const Positioned.fill(child: KkfcCanvasWaves()),

            // Main responsive layout
            LayoutBuilder(
              builder: (context, constraints) {
                // Tablet / desktop widescreen layout (split 2 panes)
                if (constraints.maxWidth >= 720) {
                  return Row(
                    children: [
                      // Left Pane: Receipt Breakdown (~380-420px width)
                      SizedBox(
                        width: constraints.maxWidth * 0.38 > 420.0
                            ? 420.0
                            : (constraints.maxWidth * 0.38 < 360.0
                                ? 360.0
                                : constraints.maxWidth * 0.38),
                        child: CheckoutReceiptPane(
                          order: displayOrder,
                          vatExemptCentavos: checkoutState.vatExemptCentavos,
                          appliedDiscountLabel:
                              checkoutState.appliedDiscountType?.label,
                          onBack: _handleBack,
                        ),
                      ),

                      // Subtle divider
                      const VerticalDivider(
                        width: 1.0,
                        thickness: 1.0,
                        color: KkfcColors.border,
                      ),

                      // Right Pane: Keypad & Tender Controls
                      Expanded(
                        child: _buildChoreographedKeypadPane(
                          context,
                          CheckoutKeypadPane(
                            order: _effectiveOrder,
                            onPaymentSuccess: _handlePaymentSuccess,
                          ),
                        ),
                      ),
                    ],
                  );
                }

                // Mobile narrow screen layout (Tabbed or toggleable)
                return Column(
                  children: [
                    Material(
                      color: KkfcColors.surface,
                      child: TabBar(
                        controller: _tabController,
                        indicatorColor: KkfcColors.action,
                        indicatorWeight: 3.0,
                        labelColor: KkfcColors.ink,
                        unselectedLabelColor: KkfcColors.ink3,
                        tabs: const [
                          Tab(icon: Icon(Icons.receipt_long), text: 'Receipt'),
                          Tab(icon: Icon(Icons.calculate), text: 'Keypad / Pay'),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          CheckoutReceiptPane(
                            order: displayOrder,
                            vatExemptCentavos: checkoutState.vatExemptCentavos,
                            appliedDiscountLabel:
                                checkoutState.appliedDiscountType?.label,
                            onBack: _handleBack,
                          ),
                          CheckoutKeypadPane(
                            order: _effectiveOrder,
                            onPaymentSuccess: _handlePaymentSuccess,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.orders);
    }
  }

  static RecentOrder _createFallbackSampleOrder() {
    return RecentOrder(
      id: 'ord-demo-1001-16329',
      orderCode: '1001-16329',
      ticketNumber: '#16329',
      channel: 'Pick Up',
      tableOrPickup: 'Pick Up',
      tab: RecentOrderTab.forPayment,
      orderStatus: 'COMPLETED',
      statusLabel: 'Completed',
      paymentStatus: 'UNPAID',
      createdAt: DateTime.now(),
      subtotalCentavos: 4300,
      totalCentavos: 4581,
      items: [
        const RecentOrderItem(
          id: 'item-1',
          name: 'Linguini with Clam Sauce',
          quantity: 1,
          unitPriceCentavos: 1500,
        ),
        const RecentOrderItem(
          id: 'item-2',
          name: 'Ribeye',
          quantity: 1,
          unitPriceCentavos: 1800,
          modifiers: ['Medium'],
        ),
        const RecentOrderItem(
          id: 'item-3',
          name: 'Avocado Swiss Burger',
          quantity: 1,
          unitPriceCentavos: 1000,
          modifiers: ['Medium', 'Sweet Potato Fries'],
          notes: ['No Lettuce', 'Plus Tomato'],
        ),
      ],
    );
  }
}
