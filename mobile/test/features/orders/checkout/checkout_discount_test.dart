import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/orders/checkout/data/repositories/checkout_repository.dart';
import 'package:mobile/features/orders/checkout/presentation/pages/checkout_screen.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

class _RecordingDiscountCheckoutRepository extends CheckoutRepository {
  _RecordingDiscountCheckoutRepository({
    this.discountResponse,
    this.discountError,
  }) : super(Dio());

  final Map<String, dynamic>? discountResponse;
  final Object? discountError;

  String? lastOrderId;
  String? lastDiscountType;
  String? lastIdNumber;
  String? lastHolderName;

  @override
  Future<Map<String, dynamic>> applyDiscount({
    required String orderId,
    required String discountType,
    required String idNumber,
    required String holderName,
  }) async {
    lastOrderId = orderId;
    lastDiscountType = discountType;
    lastIdNumber = idNumber;
    lastHolderName = holderName;

    if (discountError != null) throw discountError!;
    return discountResponse ?? <String, dynamic>{};
  }
}

RecentOrder _buildUuidOrder() {
  return RecentOrder(
    id: '11111111-2222-3333-4444-555555555555',
    orderCode: 'GC-00108',
    ticketNumber: '#108',
    channel: 'Dine In',
    tableOrPickup: 'Table 2',
    tab: RecentOrderTab.forPayment,
    orderStatus: 'COMPLETED',
    statusLabel: 'Completed',
    paymentStatus: 'UNPAID',
    createdAt: DateTime(2026, 12, 1, 13, 0),
    subtotalCentavos: 11200, // ₱112.00 -> VAT-ex ₱100.00, VAT exempt ₱12.00, 20% off ₱20.00, total ₱80.00
    totalCentavos: 11200,
    items: const [
      RecentOrderItem(
        id: 'item-1',
        name: 'Chicken Inasal',
        quantity: 1,
        unitPriceCentavos: 11200,
      ),
    ],
  );
}

void main() {
  group('Checkout Discount Flow', () {
    testWidgets(
      'opens discount popup, submits POST /orders/:orderId/discount, and updates left receipt pane',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _RecordingDiscountCheckoutRepository(
          discountResponse: {
            'order_discount_id': 'disc-1',
            'discount_type': 'SENIOR_CITIZEN',
            'vat_exempt_amount': '12.00',
            'discount_amount': '20.00',
            'total': '80.00',
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [checkoutRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        // Discount button sits next to quick peso denominations
        final discountButton = find.byKey(
          const ValueKey('checkout-discount-button'),
        );
        expect(discountButton, findsOneWidget);
        expect(find.text('Discount'), findsOneWidget);

        // Open popup
        await tester.tap(discountButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('checkout-discount-dialog')),
          findsOneWidget,
        );
        expect(find.text('Senior Citizen'), findsOneWidget);
        expect(find.text('PWD'), findsOneWidget);

        // Select Senior Citizen option
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-option-senior_citizen')),
        );
        await tester.pumpAndSettle();

        // Enter ID number and holder name
        final idInput = find.byKey(const ValueKey('checkout-discount-id-input'));
        final holderInput = find.byKey(
          const ValueKey('checkout-discount-holder-input'),
        );
        await tester.enterText(
          find.descendant(of: idInput, matching: find.byType(TextField)),
          'OSCA-2026-001234',
        );
        await tester.enterText(
          find.descendant(of: holderInput, matching: find.byType(TextField)),
          'Juan Dela Cruz',
        );
        await tester.pumpAndSettle();

        // Apply discount
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-apply-button')),
        );
        await tester.pumpAndSettle();

        // Dialog closes and repository received exact API payload
        expect(
          find.byKey(const ValueKey('checkout-discount-dialog')),
          findsNothing,
        );
        expect(repo.lastOrderId, '11111111-2222-3333-4444-555555555555');
        expect(repo.lastDiscountType, 'SENIOR_CITIZEN');
        expect(repo.lastIdNumber, 'OSCA-2026-001234');
        expect(repo.lastHolderName, 'Juan Dela Cruz');

        // Left receipt pane reflects VAT exempt, discount, and new discounted total/amount due
        expect(
          find.byKey(const ValueKey('checkout-vat-exempt-text')),
          findsOneWidget,
        );
        expect(find.text('-12.00'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('checkout-discount-text')),
          findsOneWidget,
        );
        expect(find.text('-20.00'), findsOneWidget);
        expect(find.text('80.00'), findsNWidgets(2)); // Total & Amount Due
        expect(find.text('Discounted'), findsOneWidget);
      },
    );

    testWidgets(
      'shows backend error inline inside discount dialog when request fails',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _RecordingDiscountCheckoutRepository(
          discountError: const CheckoutException(
            'Order already has a discount.',
            code: 'ORDER_ALREADY_DISCOUNTED',
            statusCode: 409,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [checkoutRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('checkout-discount-button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-option-pwd')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('checkout-discount-id-input')),
            matching: find.byType(TextField),
          ),
          'PWD-2026-999',
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('checkout-discount-holder-input')),
            matching: find.byType(TextField),
          ),
          'Maria Clara',
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-apply-button')),
        );
        await tester.pumpAndSettle();

        // Dialog stays open and shows backend error
        expect(
          find.byKey(const ValueKey('checkout-discount-dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('checkout-discount-error-banner')),
          findsOneWidget,
        );
        expect(find.text('Order already has a discount.'), findsOneWidget);
      },
    );
  });
}
