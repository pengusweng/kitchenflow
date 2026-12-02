import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_detail_pane.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_orders_master_pane.dart';
import 'package:mobile/features/orders/screens/orders_screen.dart';

void main() {
  group('Recent Orders screen enhancements', () {
    testWidgets(
      'WT-MOB-ORDERS-ENH-001 shows Proceed to Payment button under merged Open tab for eligible unpaid orders and hides under Closed tab',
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

        final checkoutBtn = find.byKey(
          const ValueKey('order-detail-checkout-button'),
        );

        // 1. Open tab (merged with For Payment): eligible unpaid order shows Proceed to Payment
        expect(
          find.byKey(const Key('recent-orders-tab-for-payment')),
          findsNothing,
        );
        expect(checkoutBtn, findsOneWidget);

        // 2. Closed tab: completed paid / cancelled orders must NOT show Proceed to Payment
        await tester.tap(find.byKey(const Key('recent-orders-tab-closed')));
        await tester.pumpAndSettle();
        expect(checkoutBtn, findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-ENH-002 displays complete pricing details including modifier add-ons, line totals, VAT exempt, and discount type',
      (tester) async {
        final order = RecentOrder(
          id: 'ord-priced-1',
          orderCode: 'GC-00201',
          ticketNumber: '#201',
          channel: 'Dine In',
          tableOrPickup: 'Table 5',
          tab: RecentOrderTab.forPayment,
          orderStatus: 'COMPLETED',
          statusLabel: 'Completed',
          paymentStatus: 'UNPAID',
          createdAt: DateTime(2026, 12, 1, 14, 0),
          subtotalCentavos: 11200,
          vatExemptCentavos: 1200,
          discountAmountCentavos: 2000,
          discountType: 'SENIOR_CITIZEN',
          totalCentavos: 8000,
          items: const [
            RecentOrderItem(
              id: 'item-1',
              name: 'Korean Fried Chicken',
              quantity: 2,
              unitPriceCentavos: 5000,
              modifierPriceCentavos: 600,
              modifiers: ['Extra Soy Garlic'],
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: counterTheme,
              home: Scaffold(body: RecentOrderDetailPane(order: order)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Line total (2 * (50 + 6) = 112.00) and breakdown with add-on price
        expect(find.text(formatPeso(11200)), findsWidgets);
        expect(
          find.text('2 × ${formatPeso(5000)} (+${formatPeso(600)} add-ons)'),
          findsOneWidget,
        );

        // Complete financial breakdown in pinned footer
        expect(find.text('Subtotal:'), findsOneWidget);
        expect(find.text('VAT Exempt (12%):'), findsOneWidget);
        expect(find.text('-${formatPeso(1200)}'), findsOneWidget);
        expect(find.text('Discount (Senior Citizen):'), findsOneWidget);
        expect(find.text('-${formatPeso(2000)}'), findsOneWidget);
        expect(find.text('Total:'), findsOneWidget);
        expect(find.text(formatPeso(8000)), findsWidgets);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-ENH-003 burgers the left master panel into a slide-in drawer on vertical screens',
      (tester) async {
        // Vertical portrait screen (e.g., tablet portrait or phone)
        tester.view.physicalSize = const Size(600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Left panel is hidden inside drawer initially; burger button is visible
        expect(find.byType(RecentOrdersMasterPane), findsNothing);
        final burgerButton = find.byKey(
          const ValueKey('recent-orders-drawer-button'),
        );
        expect(burgerButton, findsOneWidget);
        expect(
          find.descendant(of: burgerButton, matching: find.text('Order list')),
          findsOneWidget,
        );

        // Tap burger button to open drawer containing the left panel
        await tester.tap(burgerButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('recent-orders-drawer')),
          findsOneWidget,
        );
        expect(find.byType(RecentOrdersMasterPane), findsOneWidget);

        // Selecting an order from the drawer closes the drawer
        await tester.tap(find.text('#1001-16331'));
        await tester.pumpAndSettle();

        expect(find.byType(RecentOrdersMasterPane), findsNothing);
        expect(find.text('Order 1001-16331'), findsOneWidget);
      },
    );
  });
}
