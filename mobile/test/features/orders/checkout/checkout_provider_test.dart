import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

RecentOrder _createTestOrder({
  String id = 'ord-demo-001',
  int totalCentavos = 4581,
  int subtotalCentavos = 4300,
}) {
  return RecentOrder(
    id: id,
    orderCode: '1001-16329',
    ticketNumber: '#16329',
    channel: 'Pick Up',
    tableOrPickup: 'Pick Up',
    tab: RecentOrderTab.forPayment,
    orderStatus: 'COMPLETED',
    statusLabel: 'Completed',
    paymentStatus: 'UNPAID',
    createdAt: DateTime(2026, 12, 1, 10, 30),
    subtotalCentavos: subtotalCentavos,
    totalCentavos: totalCentavos,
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

void main() {
  group('CheckoutNotifier Unit Tests', () {
    test(
      'UT-MOB-CHECKOUT-001 initial state defaults to Cash with zero input and correct order total',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final order = _createTestOrder();
        final state = container.read(checkoutProvider(order));

        expect(state.order.totalCentavos, equals(4581));
        expect(state.rawInput, isEmpty);
        expect(state.amountTenderedCentavos, equals(0));
        expect(state.selectedPaymentMethod, equals('CASH'));
        expect(state.changeCentavos, equals(0));
        expect(state.remainingBalanceCentavos, equals(4581));
        expect(state.canSubmit, isFalse);
        expect(state.isProcessing, isFalse);
        expect(state.isSuccessful, isFalse);
      },
    );

    test(
      'UT-MOB-CHECKOUT-002 digit entry handles digits, decimal point once, backspace, and clear',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final order = _createTestOrder();
        final notifier = container.read(checkoutProvider(order).notifier);

        // Press '5' then '0'
        notifier.pressDigit('5');
        notifier.pressDigit('0');
        var state = container.read(checkoutProvider(order));
        expect(state.rawInput, equals('50'));
        expect(state.amountTenderedCentavos, equals(5000));

        // Press decimal '.' then '5'
        notifier.pressDigit('.');
        notifier.pressDigit('5');
        state = container.read(checkoutProvider(order));
        expect(state.rawInput, equals('50.5'));
        expect(state.amountTenderedCentavos, equals(5050));

        // Second decimal '.' is ignored
        notifier.pressDigit('.');
        state = container.read(checkoutProvider(order));
        expect(state.rawInput, equals('50.5'));

        // Max 2 decimal places
        notifier.pressDigit('0');
        notifier.pressDigit('9'); // should be ignored
        state = container.read(checkoutProvider(order));
        expect(state.rawInput, equals('50.50'));

        // Backspace
        notifier.pressBackspace();
        state = container.read(checkoutProvider(order));
        expect(state.rawInput, equals('50.5'));

        // Clear
        notifier.clearInput();
        state = container.read(checkoutProvider(order));
        expect(state.rawInput, isEmpty);
        expect(state.amountTenderedCentavos, equals(0));
      },
    );

    test(
      'UT-MOB-CHECKOUT-003 setExact and setPresetAmount set the exact input and centavos',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final order = _createTestOrder(totalCentavos: 4581);
        final notifier = container.read(checkoutProvider(order).notifier);

        // Exact sets 45.81
        notifier.setExact();
        var state = container.read(checkoutProvider(order));
        expect(state.rawInput, equals('45.81'));
        expect(state.amountTenderedCentavos, equals(4581));
        expect(state.changeCentavos, equals(0));
        expect(state.remainingBalanceCentavos, equals(0));
        expect(state.canSubmit, isTrue);

        // Preset 50 pesos
        notifier.setPresetAmount(50);
        state = container.read(checkoutProvider(order));
        expect(state.rawInput, equals('50'));
        expect(state.amountTenderedCentavos, equals(5000));
        expect(state.changeCentavos, equals(419)); // 5000 - 4581 = 419 centavos
        expect(state.canSubmit, isTrue);

        // Preset 1000 pesos
        notifier.setPresetAmount(1000);
        state = container.read(checkoutProvider(order));
        expect(state.amountTenderedCentavos, equals(100000));
        expect(state.changeCentavos, equals(95419));
      },
    );

    test(
      'UT-MOB-CHECKOUT-004 calculates remaining balance due when tender is less than total',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final order = _createTestOrder(totalCentavos: 4581);
        final notifier = container.read(checkoutProvider(order).notifier);

        // Tender 20.00
        notifier.pressDigit('2');
        notifier.pressDigit('0');
        final state = container.read(checkoutProvider(order));

        expect(state.amountTenderedCentavos, equals(2000));
        expect(state.remainingBalanceCentavos, equals(2581));
        expect(state.changeCentavos, equals(0));
        expect(state.canSubmit, isFalse);
      },
    );

    test(
      'UT-MOB-CHECKOUT-005 payment method switching automatically sets exact amount for non-cash',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final order = _createTestOrder(totalCentavos: 4581);
        final notifier = container.read(checkoutProvider(order).notifier);

        // Switch to CARD: exact amount is set, requires payment reference before submit
        notifier.setPaymentMethod('CARD');
        var state = container.read(checkoutProvider(order));
        expect(state.selectedPaymentMethod, equals('CARD'));
        expect(state.rawInput, equals('45.81'));
        expect(state.canSubmit, isFalse);

        notifier.setPaymentReference('AUTH-123456');
        state = container.read(checkoutProvider(order));
        expect(state.canSubmit, isTrue);

        // Switch to E_WALLET: clears stale reference, enables submit once reference entered
        notifier.setPaymentMethod('E_WALLET');
        state = container.read(checkoutProvider(order));
        expect(state.selectedPaymentMethod, equals('E_WALLET'));
        expect(state.canSubmit, isFalse);

        notifier.setPaymentReference('GCASH-789012');
        state = container.read(checkoutProvider(order));
        expect(state.canSubmit, isTrue);
      },
    );

    test(
      'UT-MOB-CHECKOUT-006 processPayment completes tender and records change return',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final order = _createTestOrder(totalCentavos: 4581);
        final notifier = container.read(checkoutProvider(order).notifier);

        notifier.setPresetAmount(50); // 50.00 pesos
        final success = await notifier.processPayment();

        expect(success, isTrue);
        final state = container.read(checkoutProvider(order));
        expect(state.isSuccessful, isTrue);
        expect(state.isProcessing, isFalse);
        expect(state.changeGivenCentavos, equals(419));
      },
    );
  });
}
