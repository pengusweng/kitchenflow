import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/seed/sample_recent_orders.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
import 'package:mobile/features/orders/screens/orders_screen.dart';

void main() {
  group('For Payment and Closed Tabs - Unit Tests', () {
    test(
      'UT-MOB-ORDERS-FOR-PAYMENT-001 isEligibleForPayment requires COMPLETED and strictly UNPAID (no paid orders)',
      () {
        final now = DateTime.now();

        // 1. COMPLETED and UNPAID: strictly eligible for For Payment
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

        // 3. PREPARING and UNPAID: not completed, not in For Payment
        final preparingUnpaid = completedUnpaid.copyWith(
          orderStatus: 'PREPARING',
          statusLabel: 'Preparing in kitchen',
        );
        expect(preparingUnpaid.isCompleted, isFalse);
        expect(preparingUnpaid.isEligibleForPayment, isFalse);

        // 4. CONFIRMED and UNPAID: not completed, not in For Payment
        final confirmedUnpaid = completedUnpaid.copyWith(
          orderStatus: 'CONFIRMED',
          statusLabel: 'Confirmed',
        );
        expect(confirmedUnpaid.isCompleted, isFalse);
        expect(confirmedUnpaid.isEligibleForPayment, isFalse);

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
      },
    );

    test(
      'UT-MOB-ORDERS-FOR-PAYMENT-002 RecentOrdersState on For Payment tab strictly excludes all paid orders',
      () {
        final orders = createSampleRecentOrders();
        final state = RecentOrdersState(
          orders: orders,
          selectedTab: RecentOrderTab.forPayment,
        );

        // In sample data: exactly 2 completed unpaid orders (1001-16326 and 1001-16321)
        expect(state.countForTab(RecentOrderTab.forPayment), 2);
        expect(state.filteredOrders.length, 2);

        // Strict requirement: NO paid orders in the For Payment tab
        for (final order in state.filteredOrders) {
          expect(order.isCompleted, isTrue);
          expect(order.isUnpaid, isTrue);
          expect(order.isPaid, isFalse);
        }

        final paidOrdersInForPayment =
            state.filteredOrders.where((o) => o.isPaid).toList();
        expect(paidOrdersInForPayment, isEmpty);
      },
    );

    test(
      'UT-MOB-ORDERS-FOR-PAYMENT-003 isEligibleForClosed and resolveOrderTab strictly filter Closed tab',
      () {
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
      },
    );

    test(
      'UT-MOB-ORDERS-FOR-PAYMENT-004 Closed tab excludes unpaid completed orders and includes cancelled orders',
      () {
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
      },
    );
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

        // 3. For Payment tab shows only COMPLETED UNPAID orders
        expect(find.text('#1001-16326'), findsOneWidget); // Completed, Unpaid
        expect(find.text('#1001-16321'), findsOneWidget); // Completed, Unpaid

        // Strictly NO paid orders in For Payment tab:
        expect(find.text('#1001-16329'), findsNothing); // Completed, Paid -> MUST NOT APPEAR
        expect(find.text('#1001-16325'), findsNothing); // Completed, Paid -> MUST NOT APPEAR
        expect(find.text('#1001-16323'), findsNothing); // Completed, Paid -> MUST NOT APPEAR

        // Open orders do not appear:
        expect(find.text('#1001-16330'), findsNothing); // Preparing
        expect(find.text('#1001-16331'), findsNothing); // Confirmed

        // 4. Cards display the amber Unpaid badge; no Paid badges appear in list
        expect(
          find.byKey(const ValueKey('payment-badge-unpaid')),
          findsWidgets,
        );
        expect(
          find.byKey(const ValueKey('payment-badge-paid')),
          findsNothing,
        );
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
        await tester.tap(
          find.byKey(const Key('recent-orders-tab-closed')),
        );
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
  });
}
