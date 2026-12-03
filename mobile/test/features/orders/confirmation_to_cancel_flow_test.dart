import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/data/models/order_draft_models.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_step_view.dart';
import 'package:mobile/features/new_order/providers/order_draft_provider.dart';
import 'package:mobile/features/order_entry/data/repositories/order_entry_repository.dart';

class _FakeOrderEntryRepository implements OrderEntryRepository {
  final voidedOrderIds = <String>[];

  @override
  Future<Map<String, dynamic>> createOrder({
    required MenuChannel channel,
    required List<CartLine> lines,
    String? reference,
    String? merchantStoreReference,
    String? notes,
  }) async => {};

  @override
  Future<Map<String, dynamic>> getOrder(String orderId) async => {
    'order_id': orderId,
    'status': 'VOIDED',
  };

  @override
  Future<Map<String, dynamic>> confirmOrder({
    required String orderId,
    String? paymentMethod,
    String? paymentStatus,
    String? paymentReference,
  }) async => {};

  @override
  Future<Map<String, dynamic>> cancelDraftOrder({
    required String orderId,
    String? cancellationReason,
  }) async => {'order_id': orderId, 'status': 'CANCELLED'};

  @override
  Future<Map<String, dynamic>> voidDraftOrder({required String orderId}) async {
    voidedOrderIds.add(orderId);
    return {'order_id': orderId, 'status': 'VOIDED'};
  }
}

void main() {
  testWidgets(
    'WT-MOB-CANCEL-014 ReviewOrderStepView (Step 3 Review): Shows "Void order" below "Confirm and send", opens confirmation dialog without reason screen, and voids draft order',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      var confirmCalled = false;
      var voidOrderCallbackCalled = false;

      final fakeRepo = _FakeOrderEntryRepository();

      final container = ProviderContainer(
        overrides: [orderEntryRepositoryProvider.overrideWithValue(fakeRepo)],
      );
      addTearDown(container.dispose);
      container
          .read(activeOrderDraftProvider.notifier)
          .set(
            const OrderDraft(
              orderId: 'mock-order-id',
              orderCode: 'ORD-2026-1105-017',
              orderNumber: 17,
              brandId: 'brand-1',
              channel: 'DINE_IN',
              status: 'DRAFT',
              ticketNumber: 'T-017',
            ),
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: counterTheme,
            home: Scaffold(
              body: ReviewOrderStepView(
                onConfirm: () => confirmCalled = true,
                onCancelOrder: () => voidOrderCallbackCalled = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verify Review shows "Confirm and send" and "Void order" below it
      expect(find.text('Confirm and send'), findsOneWidget);
      expect(find.text('Void order'), findsOneWidget);
      expect(find.text('Cancel order'), findsNothing);

      // 2. Tap "Void order" -> opens confirmation dialog directly (no reason screen)
      await tester.tap(find.byKey(const ValueKey('void-order-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('void-order-confirm-dialog')),
        findsOneWidget,
      );
      expect(find.text('Void Order ORD-2026-1105-017?'), findsOneWidget);
      expect(find.text('Reason for cancelling'), findsNothing);

      // 3. Tap "Cancel" in dialog to stay on Review
      await tester.tap(find.byKey(const ValueKey('void-order-cancel-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('void-order-confirm-dialog')),
        findsNothing,
      );
      expect(fakeRepo.voidedOrderIds, isEmpty);
      expect(voidOrderCallbackCalled, isFalse);

      // 4. Tap "Void order" again and confirm
      await tester.tap(find.byKey(const ValueKey('void-order-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('void-order-confirm-button')));
      await tester.pumpAndSettle();

      expect(fakeRepo.voidedOrderIds, ['mock-order-id']);
      expect(voidOrderCallbackCalled, isTrue);
      expect(confirmCalled, isFalse);
      expect(container.read(activeOrderDraftProvider), isNull);
    },
  );
}
