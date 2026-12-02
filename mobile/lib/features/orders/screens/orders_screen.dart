import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/repositories/recent_orders_repository.dart';
import 'package:mobile/features/orders/presentation/widgets/cancel_order_confirm_dialog.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_detail_pane.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_orders_master_pane.dart';
import 'package:mobile/features/orders/presentation/widgets/refund_order_confirm_dialog.dart';
import 'package:mobile/features/orders/presentation/widgets/void_order_confirm_dialog.dart';
import 'package:mobile/features/orders/providers/menu_item_brand_lookup_provider.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
import 'package:mobile/shared/widgets/app_header.dart';
import 'package:mobile/shared/widgets/kkfc_navigation_drawer.dart';
import 'package:mobile/shared/widgets/kkfc_scaffold.dart';
import 'package:mobile/shared/widgets/toast/kkfc_toaster.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// Screen breakpoint for wide tablet/desktop layout matching MenuScreen.
const double _kWideBreakpoint = 768.0;

/// The Recent Orders screen displaying an adaptive master-detail layout.
///
/// Features the exact same background and AppHeader setup as MenuScreen:
/// - Signature navy shell AppHeader with decorative copper wave accents.
/// - Fluid organic canvas waves (KkfcCanvasWaves) grounding the master list.
/// - Docked detail surface panel on tablet/desktop.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(recentOrdersProvider.notifier).refresh();
      }
    });
  }

  void _handleBack() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.menu);
    }
  }

  Future<void> _handleVoidOrder(RecentOrder order) async {
    final voided = await showVoidOrderConfirmDialog(
      context,
      order: order,
      onConfirm: () async {
        try {
          await ref.read(recentOrdersProvider.notifier).voidOrder(order);
          return null;
        } on RecentOrdersException catch (error) {
          return error.message;
        } catch (_) {
          return 'Unable to void order. Please try again.';
        }
      },
    );
    if (voided == true && mounted) {
      KkfcToaster.success(
        context,
        message: 'Order ${order.orderCode} has been voided.',
      );
    }
  }

  Future<void> _handleCancelOrder(RecentOrder order) async {
    final cancelled = await showCancelOrderConfirmDialog(
      context,
      order: order,
      onConfirm: (reason) async {
        try {
          await ref
              .read(recentOrdersProvider.notifier)
              .cancelOrder(order, reason: reason);
          return null;
        } on RecentOrdersException catch (error) {
          return error.message;
        } catch (_) {
          return 'Unable to cancel order. Please try again.';
        }
      },
    );
    if (cancelled == true && mounted) {
      KkfcToaster.success(
        context,
        message: 'Order ${order.orderCode} has been cancelled.',
      );
    }
  }

  Future<void> _handleRefundOrder(RecentOrder order) async {
    final refunded = await showRefundOrderConfirmDialog(
      context,
      order: order,
      onConfirm: (reason) async {
        try {
          await ref
              .read(recentOrdersProvider.notifier)
              .refundOrder(order, reason: reason);
          return null;
        } on RecentOrdersException catch (error) {
          return error.message;
        } catch (_) {
          return 'Unable to refund order. Please try again.';
        }
      },
    );
    if (refunded == true && mounted) {
      KkfcToaster.success(
        context,
        message: 'Payment for order ${order.orderCode} has been refunded.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isVertical =
        size.width < _kWideBreakpoint || size.height > size.width;
    final isWide = !isVertical;
    final state = ref.watch(recentOrdersProvider);
    final userRole = ref.watch(userRoleProvider);
    final brandLookup =
        ref.watch(menuItemBrandLookupProvider).asData?.value ??
        MenuItemBrandLookup.empty;
    final selectedOrder = state.selectedOrder;
    final showProceedToPayment =
        state.selectedTab == RecentOrderTab.forPayment &&
        (selectedOrder?.isEligibleForPayment ?? false);
    final canVoidByRole = userRole == null || userRole.canVoidOrder;
    final showVoidOrder =
        state.selectedTab == RecentOrderTab.open &&
        canVoidByRole &&
        (selectedOrder?.isEligibleForVoid ?? false);
    final canCancelByRole = userRole == null || userRole.canCancelOrder;
    final showCancelOrder =
        state.selectedTab == RecentOrderTab.open &&
        canCancelByRole &&
        !showVoidOrder &&
        (selectedOrder?.isEligibleForCancel ?? false);
    final canRefundByRole = userRole == null || userRole.canRefundOrder;
    final showRefundOrder =
        state.selectedTab == RecentOrderTab.closed &&
        canRefundByRole &&
        (selectedOrder?.isEligibleForRefund ?? false);

    return KkfcScaffold(
      scaffoldKey: _scaffoldKey,
      drawer: isVertical
          ? Drawer(
              key: const ValueKey('recent-orders-drawer'),
              width: (size.width * 0.86).clamp(300.0, 390.0),
              backgroundColor: KkfcColors.canvas,
              child: SafeArea(
                child: RecentOrdersMasterPane(
                  onBack: _handleBack,
                  onOrderSelected: (order) {
                    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ),
            )
          : const KkfcNavigationDrawer(),
      body: Column(
        children: [
          // App header matching the MenuScreen setup
          AppHeader(
            title: 'Recent Orders',
            compact: !isWide,
            onNavigationTap: isVertical
                ? () => KkfcNavigationDrawer.show(context)
                : null,
          ),

          // Main body with canvas waves background
          Expanded(
            child: Stack(
              children: [
                // Fluid organic wave landscape & hand-crafted contours from the KKFC design system
                const Positioned.fill(child: KkfcCanvasWaves()),

                // Master / Detail layout
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (isWide) {
                      // Split 2-pane master-detail layout on landscape tablet/desktop
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 390.0,
                            child: RecentOrdersMasterPane(
                              onBack: _handleBack,
                              onOrderSelected: (_) {},
                            ),
                          ),
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: KkfcMotion.durScreen,
                              switchInCurve: KkfcMotion.easeOut,
                              switchOutCurve: KkfcMotion.easeIn,
                              transitionBuilder: (child, animation) {
                                if (MediaQuery.disableAnimationsOf(context)) {
                                  return child;
                                }
                                return FadeTransition(
                                  opacity: animation,
                                  child: child,
                                );
                              },
                              child: KeyedSubtree(
                                key: ValueKey(
                                  state.isLoading
                                      ? 'loading-detail'
                                      : (selectedOrder?.id ?? 'empty-detail'),
                                ),
                                child: RecentOrderDetailPane(
                                  order: selectedOrder,
                                  isLoading: state.isLoading,
                                  showProceedToPayment: showProceedToPayment,
                                  showVoidOrder: showVoidOrder,
                                  onVoidOrder: selectedOrder == null
                                      ? null
                                      : () => _handleVoidOrder(selectedOrder),
                                  showCancelOrder: showCancelOrder,
                                  onCancelOrder: selectedOrder == null
                                      ? null
                                      : () => _handleCancelOrder(selectedOrder),
                                  showRefundOrder: showRefundOrder,
                                  onRefundOrder: selectedOrder == null
                                      ? null
                                      : () => _handleRefundOrder(selectedOrder),
                                  brandLookup: brandLookup,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }

                    // Vertical / portrait layout: detail pane is primary, left panel is burgered in Drawer
                    return AnimatedSwitcher(
                      duration: KkfcMotion.durScreen,
                      switchInCurve: KkfcMotion.easeOut,
                      switchOutCurve: KkfcMotion.easeIn,
                      transitionBuilder: (child, animation) {
                        if (MediaQuery.disableAnimationsOf(context)) {
                          return child;
                        }
                        return FadeTransition(opacity: animation, child: child);
                      },
                      child: KeyedSubtree(
                        key: ValueKey(
                          state.isLoading
                              ? 'loading-detail'
                              : (selectedOrder?.id ?? 'empty-detail'),
                        ),
                        child: RecentOrderDetailPane(
                          order: selectedOrder,
                          isLoading: state.isLoading,
                          showProceedToPayment: showProceedToPayment,
                          showVoidOrder: showVoidOrder,
                          onVoidOrder: selectedOrder == null
                              ? null
                              : () => _handleVoidOrder(selectedOrder),
                          showCancelOrder: showCancelOrder,
                          onCancelOrder: selectedOrder == null
                              ? null
                              : () => _handleCancelOrder(selectedOrder),
                          showRefundOrder: showRefundOrder,
                          onRefundOrder: selectedOrder == null
                              ? null
                              : () => _handleRefundOrder(selectedOrder),
                          brandLookup: brandLookup,
                          onOpenDrawer: () =>
                              _scaffoldKey.currentState?.openDrawer(),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
