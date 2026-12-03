import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/repositories/recent_orders_repository.dart';
import 'package:mobile/features/orders/data/seed/sample_recent_orders.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
import 'package:mobile/features/orders/screens/orders_screen.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('For Payment and Closed Tabs - Unit Tests', () {
    test('UT-MOB-ORDERS-FOR-PAYMENT-001 isEligibleForPayment allows CONFIRMED, PREPARING, and COMPLETED orders that are strictly UNPAID', () {
      final now = DateTime.now();

      // 1. COMPLETED and UNPAID: eligible for For Payment
      final completedUnpaid = RecentOrder(
        id: 'ord-1',
        orderCode: 'GC-1',
        ticketNumber: 'T-1',
        channel: 'Dine In',
        tableOrPickup: 'Table 1',
        tab: RecentOrderTab.forPayment,
        orderStatus: 'COMPLETED',
        statusLabel: 'Completed',
        paymentStatus: 'UNPAID',
        totalCentavos: 1000,
        createdAt: now,
        items: const [],
      );
      expect(completedUnpaid.isCompleted, isTrue);
      expect(completedUnpaid.isUnpaid, isTrue);
      expect(completedUnpaid.isEligibleForPayment, isTrue);

      // 2. COMPLETED and PAID: MUST NOT be in For Payment
      final completedPaid = completedUnpaid.copyWith(
        id: 'ord-2',
        tab: RecentOrderTab.closed,
        paymentStatus: 'PAID',
      );
      expect(completedPaid.isCompleted, isTrue);
      expect(completedPaid.isPaid, isTrue);
      expect(completedPaid.isEligibleForPayment, isFalse);

      // 3. PREPARING and UNPAID: eligible for For Payment
      final preparingUnpaid = completedUnpaid.copyWith(
        orderStatus: 'PREPARING',
        statusLabel: 'Preparing in kitchen',
      );
      expect(preparingUnpaid.isCompleted, isFalse);
      expect(preparingUnpaid.isEligibleForPayment, isTrue);

      // 4. CONFIRMED and UNPAID: eligible for For Payment
      final confirmedUnpaid = completedUnpaid.copyWith(
        orderStatus: 'CONFIRMED',
        statusLabel: 'Confirmed',
      );
      expect(confirmedUnpaid.isCompleted, isFalse);
      expect(confirmedUnpaid.isEligibleForPayment, isTrue);

      // 5. DRAFT: not in For Payment
      final draftOrder = completedUnpaid.copyWith(
        orderStatus: 'DRAFT',
        statusLabel: 'Draft',
      );
      expect(draftOrder.isCompleted, isFalse);
      expect(draftOrder.isEligibleForPayment, isFalse);

      // 6. CANCELLED: not in For Payment
      final cancelledOrder = completedUnpaid.copyWith(
        orderStatus: 'CANCELLED',
        statusLabel: 'Cancelled',
      );
      expect(cancelledOrder.isCompleted, isFalse);
      expect(cancelledOrder.isEligibleForPayment, isFalse);

      // 7. VOIDED: not in For Payment
      final voidedOrder = completedUnpaid.copyWith(
        orderStatus: 'VOIDED',
        statusLabel: 'Voided',
      );
      expect(voidedOrder.isEligibleForPayment, isFalse);

      // 8. REFUNDED: not in For Payment
      final refundedOrder = completedUnpaid.copyWith(paymentStatus: 'REFUNDED');
      expect(refundedOrder.isEligibleForPayment, isFalse);
    });

    test('UT-MOB-ORDERS-FOR-PAYMENT-002 RecentOrdersState merges Open and unpaid orders in Open tab and excludes closed orders', () {
      final orders = createSampleRecentOrders();
      final state = RecentOrdersState(
        orders: orders,
        selectedTab: RecentOrderTab.open,
      );

      // In sample data: 4 active open + 2 unpaid completed = 6 orders in merged Open tab
      expect(state.countForTab(RecentOrderTab.open), 6);
      expect(state.filteredOrders.length, 6);

      for (final order in state.filteredOrders) {
        expect(order.isEligibleForClosed, isFalse);
        expect(order.isCancelled, isFalse);
        expect(order.isVoided, isFalse);
      }
    });

    test('UT-MOB-ORDERS-FOR-PAYMENT-003 isEligibleForClosed and resolveOrderTab strictly filter Closed tab', () {
      final now = DateTime.now();

      final baseOrder = RecentOrder(
        id: 'ord-base',
        orderCode: 'GC-BASE',
        ticketNumber: 'T-BASE',
        channel: 'Dine In',
        tableOrPickup: 'Table 1',
        tab: RecentOrderTab.open,
        statusLabel: 'Confirmed',
        createdAt: now,
        items: const [],
        totalCentavos: 1000,
      );

      // 1. Paid completed: IN CLOSED
      final paidCompleted = baseOrder.copyWith(
        orderStatus: 'COMPLETED',
        statusLabel: 'Completed',
        paymentStatus: 'PAID',
      );
      expect(paidCompleted.isEligibleForClosed, isTrue);
      expect(paidCompleted.isClosed, isTrue);
      expect(
        resolveOrderTab(orderStatus: 'COMPLETED', paymentStatus: 'PAID'),
        RecentOrderTab.closed,
      );

      // 2. Unpaid completed: NOT IN CLOSED (belongs in For Payment)
      final unpaidCompleted = baseOrder.copyWith(
        orderStatus: 'COMPLETED',
        statusLabel: 'Completed',
        paymentStatus: 'UNPAID',
      );
      expect(unpaidCompleted.isEligibleForClosed, isFalse);
      expect(unpaidCompleted.isClosed, isFalse);
      expect(
        resolveOrderTab(orderStatus: 'COMPLETED', paymentStatus: 'UNPAID'),
        RecentOrderTab.forPayment,
      );

      // 3. Unpaid cancelled: IN CLOSED
      final unpaidCancelled = baseOrder.copyWith(
        orderStatus: 'CANCELLED',
        statusLabel: 'Cancelled',
        paymentStatus: 'UNPAID',
      );
      expect(unpaidCancelled.isEligibleForClosed, isTrue);
      expect(unpaidCancelled.isClosed, isTrue);
      expect(
        resolveOrderTab(orderStatus: 'CANCELLED', paymentStatus: 'UNPAID'),
        RecentOrderTab.closed,
      );

      // 4. Paid cancelled: IN CLOSED
      final paidCancelled = baseOrder.copyWith(
        orderStatus: 'CANCELLED',
        statusLabel: 'Cancelled',
        paymentStatus: 'PAID',
      );
      expect(paidCancelled.isEligibleForClosed, isTrue);
      expect(paidCancelled.isClosed, isTrue);
      expect(
        resolveOrderTab(orderStatus: 'CANCELLED', paymentStatus: 'PAID'),
        RecentOrderTab.closed,
      );

      // 5. Open preparing / confirmed: NOT IN CLOSED
      final preparingPaid = baseOrder.copyWith(
        orderStatus: 'PREPARING',
        paymentStatus: 'PAID',
      );
      expect(preparingPaid.isEligibleForClosed, isFalse);
      expect(
        resolveOrderTab(orderStatus: 'PREPARING', paymentStatus: 'PAID'),
        RecentOrderTab.open,
      );
    });

    test('UT-MOB-ORDERS-FOR-PAYMENT-004 Closed tab excludes unpaid completed orders and includes cancelled orders', () {
      final now = DateTime.now();
      final orders = [
        ...createSampleRecentOrders(),
        RecentOrder(
          id: 'ord-cancelled-unpaid',
          orderCode: 'CANCEL-01',
          ticketNumber: 'T-CANCEL-01',
          channel: 'Dine In',
          tableOrPickup: 'Table 9',
          tab: RecentOrderTab.closed,
          orderStatus: 'CANCELLED',
          statusLabel: 'Cancelled',
          paymentStatus: 'UNPAID',
          totalCentavos: 1500,
          createdAt: now,
          items: const [],
        ),
        RecentOrder(
          id: 'ord-cancelled-paid',
          orderCode: 'CANCEL-02',
          ticketNumber: 'T-CANCEL-02',
          channel: 'Takeaway',
          tableOrPickup: 'Pick Up',
          tab: RecentOrderTab.closed,
          orderStatus: 'CANCELLED',
          statusLabel: 'Cancelled',
          paymentStatus: 'PAID',
          totalCentavos: 2500,
          createdAt: now,
          items: const [],
        ),
      ];

      final state = RecentOrdersState(
        orders: orders,
        selectedTab: RecentOrderTab.closed,
      );

      final codes = state.filteredOrders.map((o) => o.orderCode).toSet();

      // Paid completed orders: IN CLOSED
      expect(codes.contains('1001-16329'), isTrue);
      expect(codes.contains('1001-16325'), isTrue);
      expect(codes.contains('1001-16323'), isTrue);

      // Cancelled orders (paid and unpaid): IN CLOSED
      expect(codes.contains('CANCEL-01'), isTrue);
      expect(codes.contains('CANCEL-02'), isTrue);

      // Unpaid completed orders: EXCLUDED FROM CLOSED
      expect(codes.contains('1001-16326'), isFalse);
      expect(codes.contains('1001-16321'), isFalse);

      // Open orders: EXCLUDED FROM CLOSED
      expect(codes.contains('1001-16330'), isFalse);
      expect(codes.contains('1001-16331'), isFalse);
    });
  });

  group('For Payment and Closed Tabs - Widget Tests', () {
    testWidgets(
      'WT-MOB-ORDERS-FOR-PAYMENT-001 merges For Payment into Open tab showing active and unpaid completed orders',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Separate For Payment tab is removed; Open tab holds merged orders
        expect(
          find.byKey(const Key('recent-orders-tab-for-payment')),
          findsNothing,
        );
        expect(find.byKey(const Key('recent-orders-tab-open')), findsOneWidget);

        // 2. Active and unpaid completed orders all appear in Open tab
        expect(find.text('#1001-16330'), findsOneWidget); // Preparing, Unpaid
        expect(find.text('#1001-16331'), findsOneWidget); // Confirmed, Unpaid
        expect(find.text('#1001-16326'), findsOneWidget); // Completed, Unpaid
        expect(find.text('#1001-16321'), findsOneWidget); // Completed, Unpaid

        // Paid completed orders belong in Closed tab only
        expect(find.text('#1001-16329'), findsNothing);
        expect(find.text('#1001-16325'), findsNothing);
        expect(find.text('#1001-16323'), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-FOR-PAYMENT-002 channel filter chips refine orders on merged Open tab',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Filter by Dine In via smart filter dropdown -> includes #1001-16326, excludes Takeaway #1001-16321
        await tester.tap(
          find.byKey(const ValueKey('orders-smart-filter-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('orders-filter-channel-dine in')),
        );
        await tester.pumpAndSettle();

        expect(find.text('#1001-16326'), findsOneWidget);
        expect(find.text('#1001-16321'), findsNothing);

        // Filter by Takeaway via smart filter dropdown -> includes #1001-16321, excludes Dine In #1001-16326
        await tester.tap(
          find.byKey(const ValueKey('orders-smart-filter-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('orders-filter-channel-takeaway')),
        );
        await tester.pumpAndSettle();

        expect(find.text('#1001-16326'), findsNothing);
        expect(find.text('#1001-16321'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-FOR-PAYMENT-003 Closed tab shows paid completed and excludes unpaid completed',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Closed tab
        await tester.tap(find.byKey(const Key('recent-orders-tab-closed')));
        await tester.pumpAndSettle();

        // Paid completed order #1001-16329 is in Closed tab
        expect(find.text('#1001-16329'), findsOneWidget);

        // Unpaid completed orders are NOT in Closed tab
        expect(find.text('#1001-16326'), findsNothing);
        expect(find.text('#1001-16321'), findsNothing);

        // Open orders are NOT in Closed tab
        expect(find.text('#1001-16330'), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-FOR-PAYMENT-004 Open tab enables Proceed to Payment beside Void for /unpaid/today orders and shows disabled Out of payment window for orders outside /unpaid/today',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final inWindowOrder = {
          'order_id': '11111111-1111-4111-8111-111111111111',
          'order_code': 'ORD-00101',
          'order_channel': 'DINE_IN',
          'table_reference': '1',
          'status': 'CONFIRMED',
          'payment_status': 'UNPAID',
          'total': '250.00',
          'created_at': '2026-12-01T04:05:00.000Z',
          'order_items_order': <Object>[],
          'kitchen_tickets_order': {
            'ticket_number': 'T-101',
            'status': 'QUEUED',
          },
        };
        final outOfWindowOrder = {
          'order_id': '22222222-2222-4222-8222-222222222222',
          'order_code': 'ORD-00102',
          'order_channel': 'TAKEAWAY',
          'status': 'PREPARING',
          'payment_status': 'UNPAID',
          'total': '350.00',
          'created_at': '2026-11-30T04:00:00.000Z',
          'order_items_order': <Object>[],
          'kitchen_tickets_order': {
            'ticket_number': 'T-102',
            'status': 'PREPARING',
          },
        };

        final adapter = _StubAdapter((options) {
          if (options.path == '/orders/unpaid/today') {
            return _jsonResponse(200, {
              'data': [inWindowOrder],
            });
          }
          if (options.path == '/orders') {
            return _jsonResponse(200, {
              'data': [inWindowOrder, outOfWindowOrder],
            });
          }
          return _jsonResponse(404, {'message': 'Not found'});
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
          ..httpClientAdapter = adapter;
        final repo = RecentOrdersRepository(dio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [recentOrdersRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          adapter.requests.where((r) => r.path == '/orders/unpaid/today'),
          isNotEmpty,
        );
        expect(find.text('T-101'), findsOneWidget);
        expect(find.text('T-102'), findsOneWidget);

        // T-101 is returned by /unpaid/today -> Proceed to Payment enabled beside Void Order
        final checkoutBtn = find.byKey(
          const ValueKey('order-detail-checkout-button'),
        );
        final voidBtn = find.byKey(const ValueKey('order-detail-void-button'));
        expect(checkoutBtn, findsOneWidget);
        expect(voidBtn, findsOneWidget);
        expect(
          tester.getCenter(checkoutBtn).dy,
          closeTo(tester.getCenter(voidBtn).dy, 2.0),
        );
        expect(
          find.byKey(
            const ValueKey('order-detail-out-of-payment-window-button'),
          ),
          findsNothing,
        );

        // T-102 is NOT returned by /unpaid/today -> Proceed to Payment hidden,
        // disabled "Out of payment window" button shown instead
        await tester.tap(find.text('T-102'));
        await tester.pumpAndSettle();

        expect(checkoutBtn, findsNothing);
        final outOfWindowBtnFinder = find.byKey(
          const ValueKey('order-detail-out-of-payment-window-button'),
        );
        expect(outOfWindowBtnFinder, findsOneWidget);
        expect(find.text('Out of payment window'), findsOneWidget);
        final outOfWindowBtn = tester.widget<OutlinedButton>(
          outOfWindowBtnFinder,
        );
        expect(outOfWindowBtn.onPressed, isNull);
      },
    );
  });
}
