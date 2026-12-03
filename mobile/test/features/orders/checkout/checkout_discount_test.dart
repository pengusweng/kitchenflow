import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/orders/checkout/data/repositories/checkout_repository.dart';
import 'package:mobile/features/orders/checkout/presentation/pages/checkout_screen.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/checkout_receipt_pane.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/pwd_id_formatter.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/senior_citizen_id_formatter.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

class _RecordingCheckoutRepository extends CheckoutRepository {
  _RecordingCheckoutRepository({
    this.discountResponse,
    this.discountError,
    this.paymentResponse,
  }) : super(Dio());

  final Map<String, dynamic>? discountResponse;
  final Object? discountError;
  final Map<String, dynamic>? paymentResponse;

  final List<String> callLog = [];
  String? lastOrderId;
  String? lastDiscountType;
  String? lastIdNumber;
  String? lastHolderName;
  double? lastAmountTendered;

  @override
  Future<Map<String, dynamic>> applyDiscount({
    required String orderId,
    required String discountType,
    required String idNumber,
    required String holderName,
  }) async {
    callLog.add('discount');
    lastOrderId = orderId;
    lastDiscountType = discountType;
    lastIdNumber = idNumber;
    lastHolderName = holderName;

    if (discountError != null) throw discountError!;
    return discountResponse ?? <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> processPayment({
    required String orderId,
    required String paymentMethod,
    required double amountTendered,
    String? paymentReference,
  }) async {
    callLog.add('payment');
    lastAmountTendered = amountTendered;
    return paymentResponse ?? {'change_amount': '0.00'};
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
  group('Checkout Deferred Discount Flow', () {
    testWidgets(
      'WT-MOB-CHECKOUT-DISCOUNT-001 stages, changes, and removes discount locally, then commits POST /discount right before POST /payment',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _RecordingCheckoutRepository(
          discountResponse: {
            'order_discount_id': 'disc-1',
            'discount_type': 'PWD',
            'vat_exempt_amount': '12.00',
            'discount_amount': '20.00',
            'total': '80.00',
          },
          paymentResponse: {'change_amount': '20.00'},
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [checkoutRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        final discountButton = find.byKey(
          const ValueKey('checkout-discount-button'),
        );
        expect(discountButton, findsOneWidget);

        // 1. Stage Senior Citizen discount locally
        await tester.tap(discountButton);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-option-senior_citizen')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('checkout-discount-id-input')),
            matching: find.byType(TextField),
          ),
          'OSCA-2026-001234',
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('checkout-discount-holder-input')),
            matching: find.byType(TextField),
          ),
          'Juan Dela Cruz',
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-apply-button')),
        );
        await tester.pumpAndSettle();

        // No network calls yet; left receipt pane already reflects discounted total
        expect(repo.callLog, isEmpty);
        expect(find.text('-12.00'), findsOneWidget);
        expect(find.text('-20.00'), findsOneWidget);
        expect(find.text('80.00'), findsNWidgets(2));
        expect(find.text('SC Discount'), findsOneWidget);

        // 2. Remove the staged discount locally -> restores ₱112.00
        await tester.ensureVisible(discountButton);
        await tester.tap(discountButton);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-remove-button')),
        );
        await tester.pumpAndSettle();

        expect(repo.callLog, isEmpty);
        expect(find.text('Discount'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('checkout-discount-text')),
          findsNothing,
        );
        expect(find.text('112.00'), findsWidgets);

        // 3. Stage PWD discount locally with raw digits -> auto-hyphenated to PSGC format
        await tester.ensureVisible(discountButton);
        await tester.tap(discountButton);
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
          '1376040000000123',
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('checkout-discount-holder-input')),
            matching: find.byType(TextField),
          ),
          'Maria Clara',
        );
        await tester.pumpAndSettle();
        expect(find.text('13-7604-000-0000123'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-apply-button')),
        );
        await tester.pumpAndSettle();

        expect(repo.callLog, isEmpty);
        expect(find.text('PWD Discount'), findsOneWidget);

        // 4. Tender ₱100 and tap Complete Cash Tender -> commits POST /discount then POST /payment
        await tester.tap(find.byKey(const ValueKey('checkout-denom-100')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-submit-payment-button')),
        );
        await tester.pumpAndSettle();

        expect(repo.callLog, ['discount', 'payment']);
        expect(repo.lastOrderId, '11111111-2222-3333-4444-555555555555');
        expect(repo.lastDiscountType, 'PWD');
        expect(repo.lastIdNumber, '13-7604-000-0000123');
        expect(repo.lastHolderName, 'Maria Clara');
        expect(repo.lastAmountTendered, 100.0);
        expect(find.text('Payment Complete'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-DISCOUNT-002 aborts payment and displays inline error banner if POST /discount fails on commit',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _RecordingCheckoutRepository(
          discountError: const CheckoutException(
            'GrabFood orders cannot be discounted.',
            code: 'DISCOUNT_NOT_ALLOWED_FOR_PLATFORM',
            statusCode: 400,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [checkoutRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        // Stage PWD discount
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-button')),
        );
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
          '175307005000018',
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

        // Attempt payment
        await tester.tap(find.byKey(const ValueKey('checkout-denom-100')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-submit-payment-button')),
        );
        await tester.pumpAndSettle();

        // Only discount was called; payment was aborted and error is shown inline
        expect(repo.callLog, ['discount']);
        expect(
          find.byKey(const ValueKey('checkout-error-banner')),
          findsOneWidget,
        );
        expect(
          find.text('GrabFood orders cannot be discounted.'),
          findsOneWidget,
        );
        expect(find.text('Payment Complete'), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-DISCOUNT-003 burgers the left receipt pane into a slide-in drawer on vertical screens',
      (tester) async {
        tester.view.physicalSize = const Size(600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CheckoutReceiptPane), findsNothing);
        final burgerButton = find.byKey(
          const ValueKey('checkout-receipt-drawer-button'),
        );
        expect(burgerButton, findsOneWidget);

        await tester.tap(burgerButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('checkout-receipt-drawer')),
          findsOneWidget,
        );
        expect(find.byType(CheckoutReceiptPane), findsOneWidget);
        expect(find.text('Chicken Inasal'), findsOneWidget);
      },
    );

    test('UT-MOB-CHECKOUT-DISCOUNT-001 PwdIdInputFormatter auto-hyphenates PSGC format and caps at 16 digits', () {
      expect(formatPwdIdDigits('13'), '13');
      expect(formatPwdIdDigits('137'), '13-7');
      expect(formatPwdIdDigits('137604'), '13-7604');
      expect(formatPwdIdDigits('137604000'), '13-7604-000');
      expect(formatPwdIdDigits('1376040000000123'), '13-7604-000-0000123');
      expect(formatPwdIdDigits('17-5307-005-000018'), '17-5307-005-000018');
      // Strips non-digits and ignores digits beyond 16
      expect(
        formatPwdIdDigits('ab13cd7604ef000gh0000123999'),
        '13-7604-000-0000123',
      );

      // Validation accepts 5, 6, and 7 trailing digits
      expect(isValidPwdIdNumber('13-7604-000-0000123'), isTrue);
      expect(isValidPwdIdNumber('17-5307-005-000018'), isTrue);
      expect(isValidPwdIdNumber('17-5307-005-00018'), isTrue);

      // Rejects too few trailing digits, missing segments, or non-digits
      expect(isValidPwdIdNumber('17-5307-005-0018'), isFalse);
      expect(isValidPwdIdNumber('13-7604-000'), isFalse);
      expect(isValidPwdIdNumber('PWD-2026-999'), isFalse);
    });

    testWidgets(
      'WT-MOB-CHECKOUT-DISCOUNT-004 blocks applying PWD discount until ID matches RR-PPMM-BBB-NNNNNNN (5-7 trailing digits)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-option-pwd')),
        );
        await tester.pumpAndSettle();

        final idField = find.descendant(
          of: find.byKey(const ValueKey('checkout-discount-id-input')),
          matching: find.byType(TextField),
        );
        final holderField = find.descendant(
          of: find.byKey(const ValueKey('checkout-discount-holder-input')),
          matching: find.byType(TextField),
        );
        final applyBtn = find.byKey(
          const ValueKey('checkout-discount-apply-button'),
        );

        // Incomplete PWD ID (only 4 trailing digits) keeps Apply disabled
        await tester.enterText(idField, '1753070051234');
        await tester.enterText(holderField, 'Maria Clara');
        await tester.pumpAndSettle();

        expect(find.text('17-5307-005-1234'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(applyBtn).enabled, isFalse);

        // 6 trailing digits (specimen format) enables Apply
        await tester.enterText(idField, '175307005000018');
        await tester.pumpAndSettle();

        expect(find.text('17-5307-005-000018'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(applyBtn).enabled, isTrue);
      },
    );

    test('UT-MOB-CHECKOUT-DISCOUNT-002 SeniorCitizenIdInputFormatter auto-prefixes OSCA-, auto-hyphenates, and validates 5-7 trailing digits', () {
      expect(formatSeniorCitizenId(''), '');
      expect(formatSeniorCitizenId('o'), 'O');
      expect(formatSeniorCitizenId('os'), 'OS');
      expect(formatSeniorCitizenId('osc'), 'OSC');
      expect(formatSeniorCitizenId('osca'), 'OSCA');
      expect(formatSeniorCitizenId('OSCA-'), 'OSCA-');
      expect(formatSeniorCitizenId('2026'), 'OSCA-2026');
      expect(formatSeniorCitizenId('20260'), 'OSCA-2026-0');
      expect(formatSeniorCitizenId('2026001234'), 'OSCA-2026-001234');
      expect(
        formatSeniorCitizenId('osca-2026-0012345999'),
        'OSCA-2026-0012345',
      );

      expect(isValidSeniorCitizenIdNumber('OSCA-2026-00123'), isTrue);
      expect(isValidSeniorCitizenIdNumber('OSCA-2026-001234'), isTrue);
      expect(isValidSeniorCitizenIdNumber('OSCA-2026-0012345'), isTrue);

      expect(isValidSeniorCitizenIdNumber('OSCA-2026-1234'), isFalse);
      expect(isValidSeniorCitizenIdNumber('OSCA-2026'), isFalse);
      expect(isValidSeniorCitizenIdNumber('2026-001234'), isFalse);
    });

    testWidgets(
      'WT-MOB-CHECKOUT-DISCOUNT-005 blocks applying Senior Citizen discount until OSCA ID matches OSCA-YYYY-NNNNNN (5-7 trailing digits)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-option-senior_citizen')),
        );
        await tester.pumpAndSettle();

        final idField = find.descendant(
          of: find.byKey(const ValueKey('checkout-discount-id-input')),
          matching: find.byType(TextField),
        );
        final holderField = find.descendant(
          of: find.byKey(const ValueKey('checkout-discount-holder-input')),
          matching: find.byType(TextField),
        );
        final applyBtn = find.byKey(
          const ValueKey('checkout-discount-apply-button'),
        );

        // Incomplete OSCA ID (4 trailing digits) auto-prefixes OSCA- and keeps Apply disabled
        await tester.enterText(idField, '20261234');
        await tester.enterText(holderField, 'Juan Dela Cruz');
        await tester.pumpAndSettle();

        expect(find.text('OSCA-2026-1234'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(applyBtn).enabled, isFalse);

        // 6 trailing digits enables Apply
        await tester.enterText(idField, '2026001234');
        await tester.pumpAndSettle();

        expect(find.text('OSCA-2026-001234'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(applyBtn).enabled, isTrue);
      },
    );

    testWidgets(
      'WT-MOB-CHECKOUT-DISCOUNT-006 shows Discount button in Card and E-Wallet modes and updates exact charge',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(home: CheckoutScreen(order: _buildUuidOrder())),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Card mode -> Discount button is visible
        await tester.tap(find.byKey(const ValueKey('checkout-method-card')));
        await tester.pumpAndSettle();
        final discountBtn = find.byKey(
          const ValueKey('checkout-discount-button'),
        );
        expect(discountBtn, findsOneWidget);

        // Apply Senior Citizen discount from Card mode
        await tester.tap(discountBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-option-senior_citizen')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('checkout-discount-id-input')),
            matching: find.byType(TextField),
          ),
          '2026001234',
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('checkout-discount-holder-input')),
            matching: find.byType(TextField),
          ),
          'Juan Dela Cruz',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-discount-apply-button')),
        );
        await tester.pumpAndSettle();

        // Card exact charge updates to ₱80.00
        expect(find.text('Charge ₱80.00'), findsOneWidget);
        expect(find.text('SC Discount'), findsOneWidget);

        // Switch to E-Wallet mode -> Discount button remains available with SC Discount
        await tester.tap(
          find.byKey(const ValueKey('checkout-method-e_wallet')),
        );
        await tester.pumpAndSettle();
        expect(discountBtn, findsOneWidget);
        expect(find.text('SC Discount'), findsOneWidget);
        expect(find.text('Charge ₱80.00'), findsOneWidget);
      },
    );
  });
}
