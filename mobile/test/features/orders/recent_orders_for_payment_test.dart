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
      final refundedOrder = completedUnpaid.copyWith(
        paymentStatus: 'REFUNDED',
      );
      expect(refundedOrder.isEligibleForPayment, isFalse);
    });

    test('UT-MOB-ORDERS-FOR-PAYMENT-002 RecentOrdersState on For Payment tab includes unpaid CONFIRMED/PREPARING/COMPLETED and excludes all paid orders', () {
      final orders = createSampleRecentOrders();
      final state = RecentOrdersState(
        orders: orders,
        selectedTab: RecentOrderTab.forPayment,
      );

      // In sample data: 4 unpaid active/completed orders
      // (1001-16326 Completed, 1001-16321 Completed, 1001-16330 Preparing, 1001-16331 Confirmed)
      expect(state.countForTab(RecentOrderTab.forPayment), 4);
      expect(state.filteredOrders.length, 4);

      // Strict requirement: NO paid orders in the For Payment tab
      for (final order in state.filteredOrders) {
        expect(order.isUnpaid, isTrue);
        expect(order.isPaid, isFalse);
        expect(order.isCancelled, isFalse);
        expect(order.isVoided, isFalse);
      }

      final paidOrdersInForPayment = state.filteredOrders
          .where((o) => o.isPaid)
          .toList();
      expect(paidOrdersInForPayment, isEmpty);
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
      'WT-MOB-ORDERS-FOR-PAYMENT-001 displays For Payment tab with only COMPLETED UNPAID orders and no paid orders',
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

        // 1. Tab exists with key and label
        final forPaymentTab = find.byKey(
          const Key('recent-orders-tab-for-payment'),
        );
        expect(forPaymentTab, findsOneWidget);
        expect(
          find.textContaining('For Payment', findRichText: true),
          findsWidgets,
        );

        // Initially Open tab is active: open orders appear
        expect(find.text('#1001-16330'), findsOneWidget);
        expect(find.text('#1001-16331'), findsOneWidget);

        // 2. Switch to For Payment tab
        await tester.tap(forPaymentTab);
        await tester.pumpAndSettle();

        // 3. For Payment tab shows unpaid CONFIRMED, PREPARING, and COMPLETED orders
        expect(find.text('#1001-16326'), findsOneWidget); // Completed, Unpaid
        expect(find.text('#1001-16321'), findsOneWidget); // Completed, Unpaid
        expect(find.text('#1001-16330'), findsOneWidget); // Preparing, Unpaid
        expect(find.text('#1001-16331'), findsOneWidget); // Confirmed, Unpaid

        // Strictly NO paid orders in For Payment tab:
        expect(
          find.text('#1001-16329'),
          findsNothing,
        ); // Completed, Paid -> MUST NOT APPEAR
        expect(
          find.text('#1001-16325'),
          findsNothing,
        ); // Completed, Paid -> MUST NOT APPEAR
        expect(
          find.text('#1001-16323'),
          findsNothing,
        ); // Completed, Paid -> MUST NOT APPEAR
        expect(
          find.text('#1001-16332'),
          findsNothing,
        ); // Preparing, Paid (GrabFood) -> MUST NOT APPEAR
        expect(
          find.text('#1001-16333'),
          findsNothing,
        ); // Preparing, Paid (foodpanda) -> MUST NOT APPEAR

        // 4. Cards display the amber Unpaid badge; no Paid badges appear in list
        expect(
          find.byKey(const ValueKey('payment-badge-unpaid')),
          findsWidgets,
        );
        expect(find.byKey(const ValueKey('payment-badge-paid')), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-FOR-PAYMENT-002 channel filter chips refine orders on For Payment tab',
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

        // Switch to For Payment tab
        await tester.tap(
          find.byKey(const Key('recent-orders-tab-for-payment')),
        );
        await tester.pumpAndSettle();

        // Filter by Dine In -> only #1001-16326
        await tester.tap(find.widgetWithText(FilterChip, 'Dine In'));
        await tester.pumpAndSettle();

        expect(find.text('#1001-16326'), findsOneWidget);
        expect(find.text('#1001-16321'), findsNothing);

        // Filter by Takeaway -> only #1001-16321
        await tester.tap(find.widgetWithText(FilterChip, 'Takeaway'));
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
      'WT-MOB-ORDERS-FOR-PAYMENT-004 For Payment tab fetches GET /orders/unpaid/today and displays CONFIRMED, PREPARING, and COMPLETED unpaid orders',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final adapter = _StubAdapter((options) {
          if (options.path == '/orders/unpaid/today') {
            return _jsonResponse(200, {
              'data': [
                {
                  'order_id': '11111111-1111-4111-8111-111111111111',
                  'order_code': 'ORD-00101',
                  'order_channel': 'DINE_IN',
                  'table_reference': '1',
                  'status': 'CONFIRMED',
                  'payment_status': 'UNPAID',
                  'total': '250.00',
                  'created_at': '2026-12-01T04:00:00.000Z',
                  'order_items_order': <Object>[],
                  'kitchen_tickets_order': {
                    'ticket_number': 'T-101',
                    'status': 'QUEUED',
                  },
                },
                {
                  'order_id': '22222222-2222-4222-8222-222222222222',
                  'order_code': 'ORD-00102',
                  'order_channel': 'TAKEAWAY',
                  'status': 'PREPARING',
                  'payment_status': 'UNPAID',
                  'total': '350.00',
                  'created_at': '2026-12-01T04:05:00.000Z',
                  'order_items_order': <Object>[],
                  'kitchen_tickets_order': {
                    'ticket_number': 'T-102',
                    'status': 'PREPARING',
                  },
                },
              ],
            });
          }
          if (options.path == '/orders') {
            return _jsonResponse(200, {'data': <Object>[]});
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

        // Switch to For Payment tab
        await tester.tap(
          find.byKey(const Key('recent-orders-tab-for-payment')),
        );
        await tester.pumpAndSettle();

        expect(
          adapter.requests.where((r) => r.path == '/orders/unpaid/today'),
          isNotEmpty,
        );
        expect(find.text('T-101'), findsOneWidget);
        expect(find.text('T-102'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('order-detail-checkout-button')),
          findsOneWidget,
        );
      },
    );
  });
}
