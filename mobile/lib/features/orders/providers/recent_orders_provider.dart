import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/repositories/recent_orders_repository.dart';
import 'package:mobile/features/orders/data/seed/sample_recent_orders.dart';

@immutable
class RecentOrdersState {
  RecentOrdersState({
    required List<RecentOrder> orders,
    List<RecentOrder>? unpaidTodayOrders,
    this.selectedTab = RecentOrderTab.open,
    this.searchQuery = '',
    this.channelFilter = 'All',
    this.paymentFilter = 'All',
    this.statusFilter = 'All',
    this.selectedOrderId,
    this.isLoading = false,
    this.errorMessage,
  }) : orders = orders.where((o) => !o.isDraft).toList(),
       unpaidTodayOrders = unpaidTodayOrders?.where((o) => !o.isDraft).toList();

  final List<RecentOrder> orders;

  /// Live list fetched from `GET /orders/unpaid/today` indicating orders
  /// currently within today's payment window.
  /// When null (offline/seed fallback), eligibility falls back to [orders].
  final List<RecentOrder>? unpaidTodayOrders;
  final RecentOrderTab selectedTab;
  final String searchQuery;
  final String channelFilter;
  final String paymentFilter;
  final String statusFilter;
  final String? selectedOrderId;
  final bool isLoading;
  final String? errorMessage;

  int get activeFilterCount {
    var count = 0;
    if (channelFilter != 'All') count++;
    if (paymentFilter != 'All') count++;
    if (statusFilter != 'All') count++;
    return count;
  }

  /// All non-draft orders merged with any additional orders returned by
  /// `GET /orders/unpaid/today` (deduplicated by order ID).
  List<RecentOrder> get _mergedOrders {
    if (unpaidTodayOrders == null || unpaidTodayOrders!.isEmpty) {
      return orders;
    }
    final byId = <String, RecentOrder>{for (final o in orders) o.id: o};
    for (final u in unpaidTodayOrders!) {
      byId.putIfAbsent(u.id, () => u);
    }
    return byId.values.toList();
  }

  /// Whether [order] was returned by `GET /orders/unpaid/today` (within the
  /// active payment window). Falls back to [RecentOrder.isEligibleForPayment]
  /// only when [unpaidTodayOrders] is null (offline/seed mode).
  bool isInPaymentWindow(RecentOrder order) {
    if (unpaidTodayOrders != null) {
      return unpaidTodayOrders!.any((u) => u.id == order.id);
    }
    return order.isEligibleForPayment;
  }

  bool _isOpenOrder(RecentOrder order) =>
      !order.isDraft && !order.isEligibleForClosed;

  List<RecentOrder> get filteredOrders {
    final source = selectedTab == RecentOrderTab.closed
        ? orders
        : _mergedOrders;

    final result = source.where((order) {
      // 0. Draft orders are strictly excluded from orders
      if (order.isDraft) return false;

      // 1. Tab filter (merged Open tab vs Closed tab)
      if (selectedTab == RecentOrderTab.closed) {
        // Closed tab shows paid/refunded completed, cancelled, and voided orders.
        if (!order.isEligibleForClosed) {
          return false;
        }
      } else {
        // Open tab merges active orders and unpaid orders awaiting payment.
        if (!_isOpenOrder(order)) {
          return false;
        }
      }

      // 2. Channel filter
      if (channelFilter != 'All' &&
          order.channel.toLowerCase() != channelFilter.toLowerCase()) {
        return false;
      }

      // 2b. Payment filter
      if (paymentFilter != 'All') {
        final matchesPayment = switch (paymentFilter.toLowerCase()) {
          'unpaid' => order.isUnpaid && !order.isRefunded,
          'paid' => order.isPaid,
          'refunded' => order.isRefunded,
          'out of window' =>
            order.isEligibleForPayment && !isInPaymentWindow(order),
          _ => true,
        };
        if (!matchesPayment) return false;
      }

      // 2c. Status filter
      if (statusFilter != 'All') {
        final label = order.statusLabel.toLowerCase();
        final matchesStatus = switch (statusFilter.toLowerCase()) {
          'confirmed' =>
            !order.isCompleted &&
                !order.isCancelled &&
                !order.isVoided &&
                (label.contains('confirmed') || label.contains('acknowledged')),
          'preparing' =>
            label.contains('preparing') ||
                label.contains('rework') ||
                label.contains('quality'),
          'ready' => label.contains('ready'),
          'completed' => order.isCompleted,
          'cancelled' => order.isCancelled,
          'voided' => order.isVoided,
          _ => true,
        };
        if (!matchesStatus) return false;
      }

      // 3. Search query filter
      if (searchQuery.trim().isNotEmpty) {
        final query = searchQuery.toLowerCase().trim();
        final matchesCode = order.orderCode.toLowerCase().contains(query);
        final matchesTicket = order.ticketNumber.toLowerCase().contains(query);
        final matchesChannel = order.channel.toLowerCase().contains(query);
        final matchesTableOrPickup = order.tableOrPickup.toLowerCase().contains(
          query,
        );
        final matchesTableRef =
            order.tableReference?.toLowerCase().contains(query) ?? false;
        final matchesExternalRef =
            order.externalOrderReference?.toLowerCase().contains(query) ??
            false;
        final matchesStoreRef =
            order.merchantStoreReference?.toLowerCase().contains(query) ??
            false;
        final matchesItems = order.items.any(
          (item) => item.name.toLowerCase().contains(query),
        );
        if (!matchesCode &&
            !matchesTicket &&
            !matchesChannel &&
            !matchesTableOrPickup &&
            !matchesTableRef &&
            !matchesExternalRef &&
            !matchesStoreRef &&
            !matchesItems) {
          return false;
        }
      }

      return true;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return result;
  }

  RecentOrder? get selectedOrder {
    final filtered = filteredOrders;
    if (filtered.isEmpty) return null;

    if (selectedOrderId != null) {
      for (final o in filtered) {
        if (o.id == selectedOrderId) return o;
      }
    }
    return filtered.first;
  }

  int countForTab(RecentOrderTab tab) {
    if (tab == RecentOrderTab.closed) {
      return orders.where((o) => !o.isDraft && o.isEligibleForClosed).length;
    }
    return _mergedOrders.where(_isOpenOrder).length;
  }

  RecentOrdersState copyWith({
    List<RecentOrder>? orders,
    List<RecentOrder>? unpaidTodayOrders,
    bool clearUnpaidTodayOrders = false,
    RecentOrderTab? selectedTab,
    String? searchQuery,
    String? channelFilter,
    String? paymentFilter,
    String? statusFilter,
    String? selectedOrderId,
    bool clearSelectedOrderId = false,
    bool? isLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return RecentOrdersState(
      orders: orders ?? this.orders,
      unpaidTodayOrders: clearUnpaidTodayOrders
          ? null
          : (unpaidTodayOrders ?? this.unpaidTodayOrders),
      selectedTab: selectedTab ?? this.selectedTab,
      searchQuery: searchQuery ?? this.searchQuery,
      channelFilter: channelFilter ?? this.channelFilter,
      paymentFilter: paymentFilter ?? this.paymentFilter,
      statusFilter: statusFilter ?? this.statusFilter,
      selectedOrderId: clearSelectedOrderId
          ? null
          : (selectedOrderId ?? this.selectedOrderId),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }
}

class RecentOrdersNotifier extends Notifier<RecentOrdersState> {
  static final _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  CancelToken? _cancelToken;

  void _cancelPendingRequest() {
    final token = _cancelToken;
    _cancelToken = null;
    if (token != null && !token.isCancelled) {
      token.cancel('Cancelled');
    }
  }

  @override
  RecentOrdersState build() {
    ref.onDispose(_cancelPendingRequest);

    ref.listen<String?>(sessionTokenProvider, (previous, next) {
      if (next == null) {
        _cancelPendingRequest();
      } else if (next != previous) {
        unawaited(loadOrders());
      }
    });

    Future.microtask(loadOrders);
    return RecentOrdersState(
      orders: createSampleRecentOrders(),
      selectedTab: RecentOrderTab.open,
      selectedOrderId: 'ord-1001-16330',
    );
  }

  /// Fetches recent orders from the backend Orders API (`GET /orders` and
  /// `GET /brands/:brandId/orders`). Falls back to existing seed state when
  /// running offline or in unmocked widget tests.
  Future<void> loadOrders({bool force = false}) async {
    if (!ref.mounted) return;
    if (state.isLoading && !force && _cancelToken != null) {
      return;
    }
    _cancelPendingRequest();
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;

    state = state.copyWith(isLoading: true);

    final repo = ref.read(recentOrdersRepositoryProvider);
    try {
      final ordersFuture = repo.fetchRecentOrders(cancelToken: cancelToken);
      final unpaidFuture = repo
          .fetchUnpaidTodayOrders(cancelToken: cancelToken)
          .then<List<RecentOrder>?>((list) => list)
          .catchError((_) => null);

      final fetched = await ordersFuture;
      final fetchedUnpaid = await unpaidFuture;
      if (!ref.mounted || cancelToken.isCancelled) return;
      state = state.copyWith(
        orders: fetched,
        unpaidTodayOrders: fetchedUnpaid,
        clearUnpaidTodayOrders: fetchedUnpaid == null,
        isLoading: false,
        clearErrorMessage: true,
      );
      final initialSelected = state.selectedOrder;
      if (initialSelected != null && !initialSelected.hasLoadedDetails) {
        unawaited(_hydrateOrderDetail(initialSelected));
      }
    } catch (_) {
      if (!ref.mounted || cancelToken.isCancelled) return;
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> refresh() => loadOrders(force: true);

  /// Refreshes today's unpaid orders from `GET /orders/unpaid/today`.
  Future<void> loadUnpaidTodayOrders() async {
    if (!ref.mounted) return;
    final repo = ref.read(recentOrdersRepositoryProvider);
    try {
      final fetchedUnpaid = await repo.fetchUnpaidTodayOrders();
      if (!ref.mounted) return;
      state = state.copyWith(unpaidTodayOrders: fetchedUnpaid);
      final selected = state.selectedOrder;
      if (selected != null && !selected.hasLoadedDetails) {
        unawaited(_hydrateOrderDetail(selected));
      }
    } catch (_) {
      // Keep existing list on transient error or unmocked test
    }
  }

  void setTab(RecentOrderTab tab) {
    final normalized = tab == RecentOrderTab.forPayment
        ? RecentOrderTab.open
        : tab;
    if (state.selectedTab == normalized) return;
    state = state.copyWith(
      selectedTab: normalized,
      paymentFilter: 'All',
      statusFilter: 'All',
      clearSelectedOrderId: true,
    );
    if (normalized == RecentOrderTab.open) {
      unawaited(loadUnpaidTodayOrders());
    }
    final selected = state.selectedOrder;
    if (selected != null && !selected.hasLoadedDetails) {
      unawaited(_hydrateOrderDetail(selected));
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setChannelFilter(String channel) {
    state = state.copyWith(channelFilter: channel);
  }

  void setPaymentFilter(String payment) {
    state = state.copyWith(paymentFilter: payment);
  }

  void setStatusFilter(String status) {
    state = state.copyWith(statusFilter: status);
  }

  void clearFilters() {
    state = state.copyWith(
      channelFilter: 'All',
      paymentFilter: 'All',
      statusFilter: 'All',
    );
  }

  void selectOrder(String orderId) {
    state = state.copyWith(selectedOrderId: orderId);
    final selected = state.selectedOrder;
    if (selected != null && !selected.hasLoadedDetails) {
      unawaited(_hydrateOrderDetail(selected));
    }
  }

  /// Voids [order] via `POST /orders/:orderId/void` and updates local state
  /// so the order immediately moves out of the Open tab into Closed.
  Future<RecentOrder> voidOrder(RecentOrder order) async {
    final repo = ref.read(recentOrdersRepositoryProvider);
    final voided = await repo.voidOrder(orderId: order.id);
    if (!ref.mounted) return voided;

    final merged = voided.copyWith(
      brandName: order.brandName ?? voided.brandName,
    );
    final updatedOrders = state.orders
        .map((existing) => existing.id == order.id ? merged : existing)
        .toList();
    final updatedUnpaid = state.unpaidTodayOrders
        ?.where((existing) => existing.id != order.id)
        .toList();

    state = state.copyWith(
      orders: updatedOrders,
      unpaidTodayOrders: updatedUnpaid,
      clearSelectedOrderId: state.selectedOrderId == order.id,
    );
    return merged;
  }

  /// Cancels [order] via `POST /orders/:orderId/cancel` and updates local state
  /// so the order immediately moves out of the Open tab into Closed.
  Future<RecentOrder> cancelOrder(
    RecentOrder order, {
    required String reason,
  }) async {
    final repo = ref.read(recentOrdersRepositoryProvider);
    final cancelled = await repo.cancelOrder(orderId: order.id, reason: reason);
    if (!ref.mounted) return cancelled;

    final merged = cancelled.copyWith(
      brandName: order.brandName ?? cancelled.brandName,
    );
    final updatedOrders = state.orders
        .map((existing) => existing.id == order.id ? merged : existing)
        .toList();
    final updatedUnpaid = state.unpaidTodayOrders
        ?.where((existing) => existing.id != order.id)
        .toList();

    state = state.copyWith(
      orders: updatedOrders,
      unpaidTodayOrders: updatedUnpaid,
      clearSelectedOrderId: state.selectedOrderId == order.id,
    );
    return merged;
  }

  /// Refunds [order]'s payment via `POST /orders/:orderId/refund` and updates
  /// local state to `REFUNDED` with the returned `refunded_at` timestamp.
  Future<RecentOrder> refundOrder(
    RecentOrder order, {
    required String reason,
  }) async {
    final repo = ref.read(recentOrdersRepositoryProvider);
    final refundedAt = await repo.refundOrder(
      orderId: order.id,
      reason: reason,
    );
    final updatedOrder = order.copyWith(
      paymentStatus: 'REFUNDED',
      lastActionAt: refundedAt,
      tab: resolveOrderTab(
        orderStatus: order.orderStatus,
        paymentStatus: 'REFUNDED',
        ticketStatus: order.ticketStatus,
      ),
    );
    if (!ref.mounted) return updatedOrder;

    final updatedOrders = state.orders
        .map((existing) => existing.id == order.id ? updatedOrder : existing)
        .toList();
    final updatedUnpaid = state.unpaidTodayOrders
        ?.where((existing) => existing.id != order.id)
        .toList();

    state = state.copyWith(
      orders: updatedOrders,
      unpaidTodayOrders: updatedUnpaid,
    );
    return updatedOrder;
  }

  Future<void> _hydrateOrderDetail(RecentOrder order) async {
    if (!_uuidRegex.hasMatch(order.id)) {
      return;
    }
    try {
      final repo = ref.read(recentOrdersRepositoryProvider);
      final detailed = await repo.fetchOrderDetail(
        brandId: order.brandId.isNotEmpty ? order.brandId : null,
        orderId: order.id,
      );
      if (!ref.mounted) return;
      if (detailed.isDraft) {
        state = state.copyWith(
          orders: state.orders.where((o) => o.id != order.id).toList(),
        );
        return;
      }
      final updated = state.orders.map((existing) {
        if (existing.id == order.id) {
          return detailed.copyWith(
            brandName: existing.brandName ?? detailed.brandName,
          );
        }
        return existing;
      }).toList();
      final updatedUnpaid = state.unpaidTodayOrders?.map((existing) {
        if (existing.id == order.id) {
          return detailed.copyWith(
            brandName: existing.brandName ?? detailed.brandName,
          );
        }
        return existing;
      }).toList();
      state = state.copyWith(orders: updated, unpaidTodayOrders: updatedUnpaid);
    } catch (_) {
      // Keep existing summary if detail request fails
    }
  }
}

final recentOrdersProvider =
    NotifierProvider<RecentOrdersNotifier, RecentOrdersState>(
      RecentOrdersNotifier.new,
    );
