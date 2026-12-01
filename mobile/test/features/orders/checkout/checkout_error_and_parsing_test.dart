import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/orders/checkout/data/repositories/checkout_repository.dart';
import 'package:mobile/features/orders/checkout/presentation/pages/checkout_screen.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

class _StubCheckoutRepository extends CheckoutRepository {
  _StubCheckoutRepository({this.response, this.error}) : super(Dio());

  final Map<String, dynamic>? response;
  final Object? error;

  @override
  Future<Map<String, dynamic>> processPayment({
    required String orderId,
    required String paymentMethod,
    required double amountTendered,
    String? paymentReference,
  }) async {
    if (error != null) throw error!;
    return response ?? <String, dynamic>{};
  }
}

RecentOrder _uuidOrder() {
  return RecentOrder(
    id: '11111111-2222-3333-4444-555555555555',
    orderCode: 'GC-00042',
    ticketNumber: '#42',
    channel: 'Dine In',
    tableOrPickup: 'Table 4',
    tab: RecentOrderTab.forPayment,
    orderStatus: 'COMPLETED',
    statusLabel: 'Completed',
    paymentStatus: 'UNPAID',
    createdAt: DateTime(2026, 12, 1, 12, 0),
    subtotalCentavos: 4581,
    totalCentavos: 4581,
    items: const [
      RecentOrderItem(
        id: 'item-1',
        name: 'Chicken Inasal',
        quantity: 1,
        unitPriceCentavos: 4581,
      ),
    ],
  );
}

void main() {
  group('Checkout backend error display & change_amount parsing', () {
    test('UT-MOB-CHECKOUT-ERROR-001 parses change_amount from both String (Prisma Decimal) and num', () async {
      final order = _uuidOrder();

      final stringRepo = _StubCheckoutRepository(
        response: {'change_amount': '4.19'},
      );
      final container1 = ProviderContainer(
        overrides: [checkoutRepositoryProvider.overrideWithValue(stringRepo)],
      );
      addTearDown(container1.dispose);

      final notifier1 = container1.read(checkoutProvider(order).notifier);
      notifier1.setPresetAmount(50);
      final ok1 = await notifier1.processPayment();
      expect(ok1, isTrue);
      expect(container1.read(checkoutProvider(order)).changeGivenCentavos, 419);

      final numRepo = _StubCheckoutRepository(
        response: {'change_amount': 4.19},
      );
      final container2 = ProviderContainer(
        overrides: [checkoutRepositoryProvider.overrideWithValue(numRepo)],
      );
      addTearDown(container2.dispose);

      final notifier2 = container2.read(checkoutProvider(order).notifier);
      notifier2.setPresetAmount(50);
      final ok2 = await notifier2.processPayment();
      expect(ok2, isTrue);
      expect(container2.read(checkoutProvider(order)).changeGivenCentavos, 419);
    });

    testWidgets(
      'WT-MOB-CHECKOUT-ERROR-001 displays inline error banner when backend rejects payment and allows dismissing it',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final order = _uuidOrder();
        final failingRepo = _StubCheckoutRepository(
          error: const CheckoutException(
            'Order is already paid.',
            code: 'ORDER_ALREADY_PAID',
            statusCode: 409,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              checkoutRepositoryProvider.overrideWithValue(failingRepo),
            ],
            child: MaterialApp(home: CheckoutScreen(order: order)),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('checkout-error-banner')),
          findsNothing,
        );

        // Tender exact and attempt payment
        await tester.tap(find.byKey(const ValueKey('checkout-denom-exact')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('checkout-submit-payment-button')),
        );
        await tester.pumpAndSettle();

        // Error banner is visible with backend message
        expect(
          find.byKey(const ValueKey('checkout-error-banner')),
          findsOneWidget,
        );
        expect(find.text('Order is already paid.'), findsOneWidget);

        // Dismiss button clears the error banner
        await tester.tap(
          find.byKey(const ValueKey('checkout-error-dismiss-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('checkout-error-banner')),
          findsNothing,
        );
      },
    );
  });
}
