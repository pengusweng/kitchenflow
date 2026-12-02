import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_card.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_orders_filter_bar.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_orders_skeleton.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';

/// Master pane for Orders.
///
/// Features:
/// - Open / Closed tab bar (Open includes active and unpaid orders)
/// - Search input and channel quick-filter chips bar
/// - Animated list of order cards with empty and loading states
class RecentOrdersMasterPane extends ConsumerStatefulWidget {
  const RecentOrdersMasterPane({
    super.key,
    required this.onOrderSelected,
    this.onBack,
  });

  final ValueChanged<RecentOrder> onOrderSelected;
  final VoidCallback? onBack;

  @override
  ConsumerState<RecentOrdersMasterPane> createState() =>
      _RecentOrdersMasterPaneState();
}

class _RecentOrdersMasterPaneState
    extends ConsumerState<RecentOrdersMasterPane> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recentOrdersProvider);
    final notifier = ref.read(recentOrdersProvider.notifier);
    final filteredOrders = state.filteredOrders;
    final selectedOrder = state.selectedOrder;

    final isClosedTab = state.selectedTab == RecentOrderTab.closed;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Container(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Tab Bar (Open / Closed) with sliding navy indicator
          Container(
            width: double.infinity,
            color: Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: KkfcSpace.s12),
            child: Stack(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildTabItem(
                        key: const Key('recent-orders-tab-open'),
                        tab: RecentOrderTab.open,
                        isSelected: !isClosedTab,
                        count: state.countForTab(RecentOrderTab.open),
                        onTap: () => notifier.setTab(RecentOrderTab.open),
                      ),
                    ),
                    const SizedBox(width: KkfcSpace.s8),
                    Expanded(
                      child: _buildTabItem(
                        key: const Key('recent-orders-tab-closed'),
                        tab: RecentOrderTab.closed,
                        isSelected: isClosedTab,
                        count: state.countForTab(RecentOrderTab.closed),
                        onTap: () => notifier.setTab(RecentOrderTab.closed),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final tabWidth =
                            (constraints.maxWidth - KkfcSpace.s8) / 2;
                        return AnimatedAlign(
                          key: const Key('recent-orders-tab-indicator'),
                          alignment: isClosedTab
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          duration: reduceMotion
                              ? Duration.zero
                              : KkfcMotion.durScreen,
                          curve: KkfcMotion.easeOut,
                          child: Container(
                            key: const Key('recent-orders-tab-indicator-bar'),
                            width: tabWidth > 0 ? tabWidth : 0,
                            height: 3.5,
                            decoration: const BoxDecoration(
                              color: KkfcColors.shell,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(KkfcRadius.pill),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(
            height: 1.0,
            thickness: KkfcBorderWidth.thin,
            color: KkfcColors.divider,
          ),

          // 2. Search and Channel Filter Bar
          RecentOrdersFilterBar(searchController: _searchController),

          // 3. Order List with animated switching on tab & filter changes
          Expanded(
            child: AnimatedSwitcher(
              duration: KkfcMotion.durScreen,
              switchInCurve: KkfcMotion.easeOut,
              switchOutCurve: KkfcMotion.easeIn,
              layoutBuilder: (currentChild, previousChildren) {
                return Stack(
                  fit: StackFit.expand,
                  children: [...previousChildren, ?currentChild],
                );
              },
              transitionBuilder: (child, animation) {
                if (MediaQuery.disableAnimationsOf(context)) {
                  return child;
                }
                final inCurve = CurvedAnimation(
                  parent: animation,
                  curve: KkfcMotion.easeOut,
                  reverseCurve: KkfcMotion.easeIn,
                );
                return FadeTransition(
                  opacity: inCurve,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.0, 0.025),
                      end: Offset.zero,
                    ).animate(inCurve),
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(
                  state.isLoading
                      ? 'orders-list-loading'
                      : 'orders-list-${state.selectedTab.name}-${state.channelFilter}-${state.paymentFilter}-${state.statusFilter}',
                ),
                child: state.isLoading
                    ? const RecentOrdersListSkeleton()
                    : (filteredOrders.isEmpty
                          ? Center(
                              key: const ValueKey('orders-empty-state'),
                              child: Padding(
                                padding: const EdgeInsets.all(KkfcSpace.s24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.receipt_long_outlined,
                                      size: 48.0,
                                      color: KkfcColors.ink3.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: KkfcSpace.s12),
                                    Text(
                                      state.searchQuery.isEmpty
                                          ? 'No ${state.selectedTab.label.toLowerCase()} orders'
                                          : 'No orders matching "${state.searchQuery}"',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: KkfcFonts.ibmPlexSans,
                                        fontSize: KkfcTextSizes.textBase,
                                        fontWeight: FontWeight.w600,
                                        color: KkfcColors.ink2,
                                      ),
                                    ),
                                    const SizedBox(height: KkfcSpace.s4),
                                    const Text(
                                      'Try selecting a different tab or resetting filters.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: KkfcFonts.ibmPlexSans,
                                        fontSize: KkfcTextSizes.textSm,
                                        color: KkfcColors.ink3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              key: const ValueKey('orders-list-view'),
                              padding: const EdgeInsets.only(
                                bottom: KkfcSpace.s16,
                              ),
                              itemCount: filteredOrders.length,
                              itemBuilder: (context, index) {
                                final order = filteredOrders[index];
                                final isSelected =
                                    selectedOrder?.id == order.id;

                                return RecentOrderCard(
                                  order: order,
                                  isSelected: isSelected,
                                  onTap: () {
                                    notifier.selectOrder(order.id);
                                    widget.onOrderSelected(order);
                                  },
                                );
                              },
                            )),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem({
    Key? key,
    required RecentOrderTab tab,
    required bool isSelected,
    required int count,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(KkfcRadius.sm),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52.0),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          vertical: KkfcSpace.s16,
          horizontal: KkfcSpace.s12,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedDefaultTextStyle(
              duration: KkfcMotion.durMicro,
              curve: KkfcMotion.easeOut,
              style: TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textBase,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? KkfcColors.ink : KkfcColors.ink3,
              ),
              child: Text(tab.label),
            ),
            const SizedBox(width: KkfcSpace.s8),
            AnimatedContainer(
              duration: KkfcMotion.durMicro,
              curve: KkfcMotion.easeOut,
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 2.5,
              ),
              decoration: BoxDecoration(
                color: isSelected ? KkfcColors.shell : KkfcColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(KkfcRadius.pill),
                border: Border.all(
                  color: isSelected ? KkfcColors.shell : KkfcColors.border,
                  width: 1.0,
                ),
              ),
              child: AnimatedDefaultTextStyle(
                duration: KkfcMotion.durMicro,
                curve: KkfcMotion.easeOut,
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textXs,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : KkfcColors.ink3,
                ),
                child: Text(count.toString()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
