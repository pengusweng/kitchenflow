import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/seed/sample_recent_orders.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_orders_master_pane.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
import 'package:mobile/features/orders/screens/orders_screen.dart';

void main() {
  group('Recent Orders Page Tests', () {
    testWidgets(
      'WT-MOB-ORDERS-PAGE-001 displays Open and Closed tabs and DOES NOT contain Voided tab',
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

        // Back button beside tabs is removed
        expect(
          find.byKey(const ValueKey('recent-orders-back-button')),
          findsNothing,
        );

        // Open and Closed tabs exist (For Payment merged into Open)
        expect(find.byType(RecentOrdersMasterPane), findsOneWidget);
        expect(find.byKey(const Key('recent-orders-tab-open')), findsOneWidget);
        expect(
          find.byKey(const Key('recent-orders-tab-for-payment')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('recent-orders-tab-closed')),
          findsOneWidget,
        );
        expect(find.textContaining('Open', findRichText: true), findsWidgets);
        expect(find.textContaining('Closed', findRichText: true), findsWidgets);

        // Explicit user requirement: "Remove the voided tab", no separate paid/unpaid tabs
        expect(find.text('Voided'), findsNothing);
        expect(find.textContaining('Voided', findRichText: true), findsNothing);
        expect(find.byKey(const Key('recent-orders-tab-paid')), findsNothing);
        expect(find.byKey(const Key('recent-orders-tab-unpaid')), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-PAGE-002 smart filter dropdown sits beside search bar with channel, payment, and status filters',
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

        final filterButton = find.byKey(
          const ValueKey('orders-smart-filter-button'),
        );
        expect(filterButton, findsOneWidget);
        expect(find.byIcon(Icons.tune_rounded), findsOneWidget);

        // Open smart filter dropdown
        await tester.tap(filterButton);
        await tester.pumpAndSettle();

        // Channel, Payment, and Status sections are present; Quick Serve is absent
        expect(find.text('CHANNEL'), findsOneWidget);
        expect(find.text('PAYMENT'), findsOneWidget);
        expect(find.text('STATUS'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('orders-filter-channel-dine in')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('orders-filter-channel-takeaway')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('orders-filter-channel-grabfood')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('orders-filter-channel-foodpanda')),
          findsOneWidget,
        );
        expect(find.text('Quick Serve'), findsNothing);

        // Selecting a filter displays the active badge and clear action
        await tester.tap(
          find.byKey(const ValueKey('orders-filter-payment-paid')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('orders-smart-filter-badge')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('orders-active-filters-clear')),
          findsOneWidget,
        );

        // Tapping Clear resets active filters
        await tester.tap(
          find.byKey(const ValueKey('orders-active-filters-clear')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('orders-smart-filter-badge')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-PAGE-003 detail pane removes components not in backend API and keeps Total',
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

        // Print and mail icons removed
        expect(find.byIcon(Icons.print_outlined), findsNothing);
        expect(find.byIcon(Icons.mail_outline_rounded), findsNothing);

        // Non-backend components removed (Payment platform, Subtotal, Tax, Server, Last Modified, Amount Due)
        expect(find.textContaining('Payment:'), findsNothing);
        expect(find.text('Subtotal:'), findsNothing);
        expect(find.text('Tax (VAT / 8.5%):'), findsNothing);
        expect(find.textContaining('Server:'), findsNothing);
        expect(find.textContaining('Last Modified:'), findsNothing);
        expect(find.textContaining('Due'), findsNothing);

        // Backend Total is present
        expect(find.text('Total:'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-PAGE-004 allows switching between Open and Closed tabs',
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

        // Initially Open tab is active: open orders appear
        expect(find.text('#1001-16330'), findsOneWidget);
        expect(find.text('#1001-16331'), findsOneWidget);
        expect(find.text('#1001-16332'), findsOneWidget);
        expect(find.text('#1001-16333'), findsOneWidget);

        // Tap on #1001-16330 to inspect its details
        await tester.tap(find.text('#1001-16330'));
        await tester.pumpAndSettle();

        // Details of open order 1001-16330 (PREPARING -> Cancel Order shown)
        expect(find.text('Order 1001-16330'), findsOneWidget);
        expect(find.text('Spicy Glazed Wings (6pcs)'), findsOneWidget);
        expect(find.text('Cancel Order'), findsOneWidget);

        // Tap on Closed tab
        await tester.tap(find.byKey(const Key('recent-orders-tab-closed')));
        await tester.pumpAndSettle();

        // Closed orders should appear (Cancel Order hidden)
        expect(find.text('#1001-16329'), findsOneWidget);
        expect(find.text('Cancel Order'), findsNothing);
        expect(find.text('#1001-16330'), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-PAGE-005 reopen order is removed and cancel order only shows on eligible open orders',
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

        // Initially open preparing order #1001-16330 is selected: Cancel Order shown, Reopen Order removed
        expect(find.text('Cancel Order'), findsOneWidget);
        expect(find.text('Reopen Order'), findsNothing);

        // Switch to closed orders tab
        await tester.tap(find.byKey(const Key('recent-orders-tab-closed')));
        await tester.pumpAndSettle();

        // Closed orders have neither Reopen Order nor Cancel Order
        expect(find.text('Reopen Order'), findsNothing);
        expect(find.text('Cancel Order'), findsNothing);

        // Switch back to open orders tab
        await tester.tap(find.byKey(const Key('recent-orders-tab-open')));
        await tester.pumpAndSettle();

        // Open preparing order shows Cancel Order, never Reopen Order
        expect(find.text('Cancel Order'), findsOneWidget);
        expect(find.text('Reopen Order'), findsNothing);
      },
    );

    testWidgets('WT-MOB-ORDERS-PAGE-006 search filters orders dynamically', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Default unpaid tab has #1001-16330 and #1001-16331
      expect(find.text('#1001-16330'), findsOneWidget);
      expect(find.text('#1001-16331'), findsOneWidget);

      // Enter search text "Glazed"
      await tester.enterText(find.byType(EditableText).first, 'Glazed');
      await tester.pumpAndSettle();

      // Only #1001-16330 has Glazed wings
      expect(find.text('#1001-16330'), findsOneWidget);
      expect(find.text('#1001-16331'), findsNothing);
    });

    testWidgets(
      'WT-MOB-ORDERS-PAGE-007 excludes DRAFT orders from state, display, and counts',
      (tester) async {
        final draftOrder = RecentOrder(
          id: 'ord-draft-001',
          orderCode: 'GC-DRAFT-001',
          ticketNumber: '#DRAFT-001',
          channel: 'Dine In',
          tableOrPickup: 'Table 9',
          tab: RecentOrderTab.open,
          orderStatus: 'DRAFT',
          statusLabel: 'Draft',
          totalCentavos: 1000,
          createdAt: DateTime.now(),
          items: const [],
        );

        final state = RecentOrdersState(
          orders: [draftOrder, ...createSampleRecentOrders()],
        );

        // Draft orders are never stored in state.orders or returned in filteredOrders
        expect(state.orders.any((o) => o.isDraft), isFalse);
        expect(state.filteredOrders.any((o) => o.isDraft), isFalse);
        expect(state.countForTab(RecentOrderTab.open), 6);
        expect(state.selectedOrder?.isDraft, isNot(true));
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-PAGE-008 search matches table number, external order reference, and merchant store reference',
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

        // Search by table number ("Table 5")
        await tester.enterText(find.byType(EditableText).first, 'Table 5');
        await tester.pumpAndSettle();
        expect(find.text('#1001-16330'), findsOneWidget);
        expect(find.text('#1001-16331'), findsNothing);
        expect(find.text('#1001-16332'), findsNothing);

        // Search by external GrabFood reference ("GF-8841")
        await tester.enterText(find.byType(EditableText).first, 'GF-8841');
        await tester.pumpAndSettle();
        expect(find.text('#1001-16332'), findsOneWidget);
        expect(find.text('#1001-16330'), findsNothing);

        // Unit check for API-parsed table_reference, external_order_reference, and merchant_store_reference
        final apiOrder = RecentOrder.fromApiJson({
          'order_id': 'ord-ref-1',
          'order_code': 'ORD-00999',
          'order_channel': 'GRABFOOD',
          'status': 'CONFIRMED',
          'payment_status': 'PAID',
          'external_order_reference': 'EXT-777',
          'merchant_store_reference': 'STORE-MANILA-01',
          'created_at': '2026-12-01T10:00:00.000Z',
          'order_items_order': <Object>[],
        });
        expect(apiOrder.externalOrderReference, 'EXT-777');
        expect(apiOrder.merchantStoreReference, 'STORE-MANILA-01');

        final byStoreRef = RecentOrdersState(
          orders: [apiOrder],
          searchQuery: 'store-manila-01',
        );
        expect(byStoreRef.filteredOrders, hasLength(1));

        final byExternalRef = RecentOrdersState(
          orders: [apiOrder],
          searchQuery: 'ext-777',
        );
        expect(byExternalRef.filteredOrders, hasLength(1));
      },
    );
  });
}
