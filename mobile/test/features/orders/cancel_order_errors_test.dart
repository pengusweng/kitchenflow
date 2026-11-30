import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/orders/cancel/data/models/cancel_order_outcome.dart';
import 'package:mobile/features/orders/cancel/data/repositories/cancel_order_repository.dart';
import 'package:mobile/features/orders/cancel/presentation/pages/cancel_order_screen.dart';

const _liveOrderId = '22222222-2222-4222-8222-222222222222';

class _FakeCancelRepository implements CancelOrderRepository {
  _FakeCancelRepository(this.result);

  CancelOrderResult result;
  final calls = <({String orderId, String? reason})>[];

  @override
  Future<CancelOrderResult> cancel({
    required String orderId,
    String? reason,
  }) async {
    calls.add((orderId: orderId, reason: reason));
    return result;
  }
}

void main() {
  Future<void> pumpScreen(
    WidgetTester tester,
    _FakeCancelRepository repository, {
    UserRole? role = UserRole.supervisor,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cancelOrderRepositoryProvider.overrideWithValue(repository),
          initialRoleProvider.overrideWithValue(role),
        ],
        child: MaterialApp(
          theme: counterTheme,
          home: const CancelOrderScreen(
            orderId: _liveOrderId,
            orderCode: 'ORD-2026-1105-088',
            ticketNumber: 'T-088',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('CancelOrderScreen - 403 Role Permissions', () {
    testWidgets(
      'WT-MOB-CANCEL-ERR-001 Cashiers see 403 error message and have cancel button disabled',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied('Not allowed', statusCode: 403),
        );
        await pumpScreen(tester, repo, role: UserRole.cashierStaff);

        expect(
          find.text('Only supervisors and superadmins may cancel orders.'),
          findsOneWidget,
        );
        final button = tester.widget<OutlinedButton>(
          find.byKey(const ValueKey('submit-cancel-order-button')),
        );
        expect(button.onPressed, isNull);
        expect(repo.calls, isEmpty);
      },
    );

    testWidgets(
      'WT-MOB-CANCEL-ERR-002 Kitchen roles see 403 error message and have cancel button disabled',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied('Not allowed', statusCode: 403),
        );
        for (final kitchenRole in [
          UserRole.kitchenStaff,
          UserRole.kitchenHead,
        ]) {
          await pumpScreen(tester, repo, role: kitchenRole);

          expect(
            find.text('Only supervisors and superadmins may cancel orders.'),
            findsOneWidget,
          );
          final button = tester.widget<OutlinedButton>(
            find.byKey(const ValueKey('submit-cancel-order-button')),
          );
          expect(button.onPressed, isNull);
          expect(repo.calls, isEmpty);
        }
      },
    );

    testWidgets(
      'WT-MOB-CANCEL-ERR-003 Supervisors and superadmins have cancel button enabled by default',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied('Not allowed', statusCode: 403),
        );
        for (final allowedRole in [
          UserRole.supervisor,
          UserRole.superadmin,
        ]) {
          await pumpScreen(tester, repo, role: allowedRole);

          expect(
            find.text('Only supervisors and superadmins may cancel orders.'),
            findsNothing,
          );
          final button = tester.widget<OutlinedButton>(
            find.byKey(const ValueKey('submit-cancel-order-button')),
          );
          expect(button.onPressed, isNotNull);
        }
      },
    );
  });

  group('CancelOrderScreen - 409 Conflict Errors', () {
    testWidgets(
      'WT-MOB-CANCEL-ERR-004 Displays "Order is already cancelled." for 409 ORDER_ALREADY_CANCELLED',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied(
            'Order is already cancelled.',
            statusCode: 409,
          ),
        );
        await pumpScreen(tester, repo);

        await tester.enterText(find.byType(TextField), 'Duplicate ticket');
        await tester.tap(
          find.byKey(const ValueKey('submit-cancel-order-button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Order is already cancelled.'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-CANCEL-ERR-005 Maps raw ORDER_ALREADY_CANCELLED to readable message',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied(
            'ORDER_ALREADY_CANCELLED',
            statusCode: 409,
          ),
        );
        await pumpScreen(tester, repo);

        await tester.enterText(find.byType(TextField), 'Duplicate ticket');
        await tester.tap(
          find.byKey(const ValueKey('submit-cancel-order-button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Order is already cancelled.'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-CANCEL-ERR-006 Displays "Cannot cancel order. Order is already completed." for 409 ORDER_ALREADY_COMPLETED',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied(
            'Cannot cancel order. Order is already completed.',
            statusCode: 409,
          ),
        );
        await pumpScreen(tester, repo);

        await tester.enterText(find.byType(TextField), 'Wrong item');
        await tester.tap(
          find.byKey(const ValueKey('submit-cancel-order-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Cannot cancel order. Order is already completed.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-CANCEL-ERR-007 Displays ticket handed over message for 409 KITCHEN_TICKET_INVALID_STATUS',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied(
            'Cannot cancel ticket. Ticket has already been handed over.',
            statusCode: 409,
          ),
        );
        await pumpScreen(tester, repo);

        await tester.enterText(find.byType(TextField), 'Guest walked away');
        await tester.tap(
          find.byKey(const ValueKey('submit-cancel-order-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Cannot cancel ticket. Ticket has already been handed over.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-CANCEL-ERR-008 Maps raw KITCHEN_TICKET_INVALID_STATUS to ticket handed over message',
      (tester) async {
        final repo = _FakeCancelRepository(
          const CancelOrderDenied(
            'KITCHEN_TICKET_INVALID_STATUS',
            statusCode: 409,
          ),
        );
        await pumpScreen(tester, repo);

        await tester.enterText(find.byType(TextField), 'Guest walked away');
        await tester.tap(
          find.byKey(const ValueKey('submit-cancel-order-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Cannot cancel ticket. Ticket has already been handed over.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
