import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/checkout/presentation/pages/checkout_screen.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_keypad_pane.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_receipt_pane.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_detail_pane.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

RecentOrder _buildTestOrder() {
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
      RecentOrderItem(
        id: 'item-2',
        name: 'Ribeye',
        quantity: 1,
        unitPriceCentavos: 1800,
        modifiers: ['Medium'],
      ),
      RecentOrderItem(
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

Widget _buildTestApp({RecentOrder? order, VoidCallback? onBack}) {
  return ProviderScope(
    child: MaterialApp(
      home: CheckoutScreen(order: order ?? _buildTestOrder(), onBack: onBack),
    ),
  );
}

void main() {
  group('CheckoutScreen Widget Tests', () {
    testWidgets(
      'WT-MOB-CHECKOUT-001 renders 2-pane commercial POS split layout on wide screen',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildTestApp());
        await tester.pumpAndSettle();

        expect(find.byType(CheckoutReceiptPane), findsOneWidget);
        expect(find.byType(CheckoutKeypadPane), findsOneWidget);
        expect(
          find.byKey(const ValueKey('checkout-receipt-pane')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('checkout-order-title')),
          findsOneWidget,
        );
        expect(find.text('Order 1001-16329'), findsOneWidget);
        expect(find.text('Pick Up'), findsWidgets);

        // Verify wave accents on background and navy header
        expect(find.byType(KkfcCanvasWaves), findsOneWidget);
        expect(find.byType(KkfcHeaderWaves), findsOneWidget);

        // Verify print and receipt icons are removed from the receipt header
        expect(
          find.descendant(
            of: find.byType(CheckoutReceiptPane),
            matching: find.byIcon(Icons.print_outlined),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(CheckoutReceiptPane),
            matching: find.byIcon(Icons.receipt_long_outlined),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-002 renders line items with modifiers (-) and special notes (*)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildTestApp());
        await tester.pumpAndSettle();

        // Check line items
        expect(find.text('Linguini with Clam Sauce'), findsOneWidget);
        expect(find.text('1 x 15.00'), findsOneWidget);

        expect(find.text('Ribeye'), findsOneWidget);
        expect(find.text('1 x 18.00'), findsOneWidget);
        expect(find.text('- Medium'), findsNWidgets(2)); // Ribeye and Burger

        expect(find.text('Avocado Swiss Burger'), findsOneWidget);
        expect(find.text('1 x 10.00'), findsOneWidget);
        expect(find.text('- Sweet Potato Fries'), findsOneWidget);

        // Check notes with asterisk prefix
        expect(find.text('* No Lettuce'), findsOneWidget);
        expect(find.text('* Plus Tomato'), findsOneWidget);

        // Check summary breakdown
        expect(
          find.byKey(const ValueKey('checkout-subtotal-text')),
          findsOneWidget,
        );
        expect(find.text('43.00'), findsOneWidget); // subtotal
        expect(
          find.byKey(const ValueKey('checkout-total-text')),
          findsOneWidget,
        );
        expect(find.text('45.81'), findsWidgets); // total & amount due
        expect(find.text('Amount Due:'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-003 keypad entry updates amount tendered and calculates change',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildTestApp());
        await tester.pumpAndSettle();

        // Submit button initially disabled (0.00 tendered < 45.81 total)
        final submitFinder = find.byKey(
          const ValueKey('checkout-submit-payment-button'),
        );
        expect(submitFinder, findsOneWidget);
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isFalse);

        // Tap preset chip '₱50'
        final chip50 = find.byKey(const ValueKey('checkout-denom-50'));
        expect(chip50, findsOneWidget);
        await tester.tap(chip50);
        await tester.pumpAndSettle();

        // Tender screen should show '₱ 50' and Change: '₱4.19'
        expect(
          find.byKey(const ValueKey('checkout-tender-amount-text')),
          findsOneWidget,
        );
        expect(find.text('₱ 50'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('checkout-change-text')),
          findsOneWidget,
        );
        expect(find.text('Change: ${formatPeso(419)}'), findsOneWidget);

        // Submit button is now enabled
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isTrue);

        // Tapping additional denomination chips keeps adding up (50 + 100 + 500 = 650)
        await tester.tap(find.byKey(const ValueKey('checkout-denom-100')));
        await tester.pumpAndSettle();
        expect(find.text('₱ 150'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('checkout-denom-500')));
        await tester.pumpAndSettle();
        expect(find.text('₱ 650'), findsOneWidget);

        // Tap clear
        final clearFinder = find.byKey(const ValueKey('checkout-clear-input'));
        expect(clearFinder, findsOneWidget);
        await tester.tap(clearFinder);
        await tester.pumpAndSettle();

        expect(find.text('₱ 0.00'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isFalse);

        // Tap digits '5', '0', '.', '0', '0'
        await tester.tap(find.byKey(const ValueKey('checkout-keypad-5')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('checkout-keypad-0')));
        await tester.pumpAndSettle();
        expect(find.text('₱ 50'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isTrue);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-004 method switching to Card and E-Wallet requires payment reference',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildTestApp());
        await tester.pumpAndSettle();

        // Cash mode does not show payment reference card
        expect(
          find.byKey(const ValueKey('checkout-payment-reference-card')),
          findsNothing,
        );

        // Tap Card method button
        final cardMethod = find.byKey(const ValueKey('checkout-method-card'));
        expect(cardMethod, findsOneWidget);
        await tester.tap(cardMethod);
        await tester.pumpAndSettle();

        // Reference input appears and submit stays disabled until reference is entered
        expect(find.text('Card Payment Reference'), findsOneWidget);
        final refInput = find.byKey(
          const ValueKey('checkout-payment-reference-input'),
        );
        expect(refInput, findsOneWidget);
        expect(find.text('Charge ${formatPeso(4581)}'), findsOneWidget);
        final submitFinder = find.byKey(
          const ValueKey('checkout-submit-payment-button'),
        );
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isFalse);

        // Entering a reference enables submit
        await tester.enterText(
          find.descendant(of: refInput, matching: find.byType(TextField)),
          'AUTH-908123',
        );
        await tester.pumpAndSettle();
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isTrue);

        // Switching to E-Wallet clears reference and requires a fresh one
        final eWalletMethod = find.byKey(
          const ValueKey('checkout-method-e_wallet'),
        );
        await tester.tap(eWalletMethod);
        await tester.pumpAndSettle();

        expect(find.text('E-Wallet Payment Reference'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isFalse);

        await tester.enterText(
          find.descendant(of: refInput, matching: find.byType(TextField)),
          'GCASH-445566',
        );
        await tester.pumpAndSettle();
        expect(tester.widget<ElevatedButton>(submitFinder).enabled, isTrue);

        // Switching back to Cash hides reference card and restores cash keypad
        await tester.tap(find.byKey(const ValueKey('checkout-method-cash')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('checkout-payment-reference-card')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('checkout-keypad-5')), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-005 full tender flow displays payment completion dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var backInvoked = false;
        await tester.pumpWidget(
          _buildTestApp(onBack: () => backInvoked = true),
        );
        await tester.pumpAndSettle();

        // Tap Exact denomination
        await tester.tap(find.byKey(const ValueKey('checkout-denom-exact')));
        await tester.pumpAndSettle();

        // Tap Complete Cash Tender
        final submitFinder = find.byKey(
          const ValueKey('checkout-submit-payment-button'),
        );
        await tester.tap(submitFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        // Completion Dialog appears
        expect(find.text('Payment Complete'), findsOneWidget);
        expect(find.text('Print Receipt'), findsNothing);
        expect(
          find.byKey(const ValueKey('checkout-dialog-done-button')),
          findsOneWidget,
        );

        // Tap Done button
        await tester.tap(
          find.byKey(const ValueKey('checkout-dialog-done-button')),
        );
        await tester.pumpAndSettle();

        expect(backInvoked, isTrue);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-006 recent order detail pane shows Proceed to Payment button for unpaid order',
      (tester) async {
        final order = _buildTestOrder();

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(body: RecentOrderDetailPane(order: order)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final buttonFinder = find.byKey(
          const ValueKey('order-detail-checkout-button'),
        );
        expect(buttonFinder, findsOneWidget);
        expect(
          find.text('Proceed to Payment (${formatPeso(order.totalCentavos)})'),
          findsOneWidget,
        );
      },
    );
  });
}
