import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/app.dart';
import 'package:mobile/app/router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/orders/checkout/presentation/pages/checkout_screen.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/screens/orders_screen.dart';

RecentOrder _sampleUnpaidOrder() {
  return RecentOrder(
    id: 'ord-trans-1001',
    orderCode: '1001-16329',
    ticketNumber: '#16329',
    channel: 'Pick Up',
    tableOrPickup: 'Pick Up',
    tab: RecentOrderTab.forPayment,
    orderStatus: 'COMPLETED',
    statusLabel: 'Completed',
    paymentStatus: 'UNPAID',
    createdAt: DateTime(2026, 12, 1, 10, 30),
    subtotalCentavos: 4300,
    totalCentavos: 4581,
    items: const [
      RecentOrderItem(
        id: 'item-1',
        name: 'Linguini with Clam Sauce',
        quantity: 1,
        unitPriceCentavos: 1500,
      ),
    ],
  );
}

void main() {
  group('Recent Orders <-> Checkout route transitions', () {
    testWidgets(
      'WT-MOB-CHECKOUT-TRANS-001 animates forward from Recent Orders to Checkout and reverses cleanly back',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final container = ProviderContainer(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-cashier-token'),
            initialRoleProvider.overrideWithValue(UserRole.cashierStaff),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: const App()),
        );
        await tester.pumpAndSettle();

        final router = container.read(routerProvider);
        router.go(AppRoutes.orders);
        await tester.pumpAndSettle();

        expect(find.byType(OrdersScreen), findsOneWidget);
        expect(find.byType(CheckoutScreen), findsNothing);

        // Push Checkout on top of Recent Orders
        router.push(AppRoutes.checkout, extra: _sampleUnpaidOrder());
        await tester.pump();
        // Mid-flight (~halfway through durLayout 320ms): both screens are present
        await tester.pump(const Duration(milliseconds: 140));
        expect(find.byType(OrdersScreen), findsOneWidget);
        expect(find.byType(CheckoutScreen), findsOneWidget);

        // Complete forward transition
        await tester.pumpAndSettle();
        expect(find.byType(CheckoutScreen), findsOneWidget);
        expect(find.byType(OrdersScreen), findsNothing);

        // Trigger back button on Checkout to pop back to Recent Orders
        await tester.tap(find.byKey(const ValueKey('checkout-back-button')));
        await tester.pump();
        // Mid-flight (~halfway through durScreen 240ms): both screens are present
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(OrdersScreen), findsOneWidget);
        expect(find.byType(CheckoutScreen), findsOneWidget);

        // Complete reverse transition
        await tester.pumpAndSettle();
        expect(find.byType(OrdersScreen), findsOneWidget);
        expect(find.byType(CheckoutScreen), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-TRANS-002 respects MediaQuery disableAnimations when transitioning between Recent Orders and Checkout',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final container = ProviderContainer(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-cashier-token'),
            initialRoleProvider.overrideWithValue(UserRole.cashierStaff),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(1200, 800),
                disableAnimations: true,
              ),
              child: const App(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final router = container.read(routerProvider);
        router.go(AppRoutes.orders);
        await tester.pumpAndSettle();

        router.push(AppRoutes.checkout, extra: _sampleUnpaidOrder());
        await tester.pump();
        await tester.pump(KkfcMotion.durLayout);
        await tester.pumpAndSettle();

        expect(find.byType(CheckoutScreen), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('checkout-back-button')));
        await tester.pumpAndSettle();

        expect(find.byType(OrdersScreen), findsOneWidget);
        expect(find.byType(CheckoutScreen), findsNothing);
      },
    );
  });
}
