import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/repositories/recent_orders_repository.dart';
import 'package:mobile/features/orders/screens/orders_screen.dart';
import 'package:mobile/shared/widgets/toast/kkfc_toaster.dart';

typedef _Handler = ResponseBody Function(RequestOptions options);

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final _Handler _handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

const _orderIdPaidCompleted = '11111111-1111-4111-8111-111111111111';
const _orderIdUnpaidOpen = '22222222-2222-4222-8222-222222222222';
const _orderIdRefunded = '33333333-3333-4333-8333-333333333333';

Map<String, dynamic> _orderJson({
  required String orderId,
  required String orderCode,
  required String channel,
  required String status,
  required String paymentStatus,
  required String ticketNumber,
  required String ticketStatus,
  String? tableReference,
}) {
  return {
    'order_id': orderId,
    'order_number': 1,
    'order_code': orderCode,
    'order_date': '2026-12-01T00:00:00.000Z',
    'brand_id': '99999999-9999-4999-8999-999999999999',
    'order_channel': channel,
    'table_reference': tableReference,
    'status': status,
    'payment_status': paymentStatus,
    'total': '520.00',
    'subtotal': '520.00',
    'confirmed_at': '2026-12-01T04:05:00.000Z',
    'completed_at': status == 'COMPLETED' ? '2026-12-01T04:20:00.000Z' : null,
    'created_at': '2026-12-01T04:00:00.000Z',
    'modified_at': '2026-12-01T04:20:00.000Z',
    'order_items_order': [
      {
        'order_item_id': '77777777-7777-4777-8777-777777777777',
        'order_id': orderId,
        'menu_item_id': '88888888-8888-4888-8888-888888888888',
        'item_name': 'Crispy Chicken Platter',
        'quantity': 1,
        'unit_price': '520.00',
        'order_item_modifiers_order_item': <Object>[],
      },
    ],
    'kitchen_tickets_order': {
      'kitchen_ticket_id': '66666666-6666-4666-8666-666666666666',
      'order_id': orderId,
      'order_code': orderCode,
      'ticket_number': ticketNumber,
      'status': ticketStatus,
    },
  };
}

void main() {
  tearDown(() {
    KkfcToaster.dismissCurrent();
  });

  group('UserRole void & refund permissions - Unit Tests', () {
    test('UT-MOB-ORDERS-REFUND-001 canRefundOrder allows only SUPERVISOR and SUPERADMIN', () {
      expect(UserRole.supervisor.canRefundOrder, isTrue);
      expect(UserRole.superadmin.canRefundOrder, isTrue);
      expect(UserRole.cashierStaff.canRefundOrder, isFalse);
      expect(UserRole.manager.canRefundOrder, isFalse);
      expect(UserRole.kitchenHead.canRefundOrder, isFalse);
      expect(UserRole.kitchenStaff.canRefundOrder, isFalse);
    });

    test('UT-MOB-ORDERS-REFUND-002 canVoidOrder allows CASHIER_STAFF, SUPERVISOR, and SUPERADMIN only', () {
      expect(UserRole.cashierStaff.canVoidOrder, isTrue);
      expect(UserRole.supervisor.canVoidOrder, isTrue);
      expect(UserRole.superadmin.canVoidOrder, isTrue);
      expect(UserRole.manager.canVoidOrder, isFalse);
      expect(UserRole.recipeManager.canVoidOrder, isFalse);
      expect(UserRole.inventoryStaff.canVoidOrder, isFalse);
    });
  });

  group('RecentOrder refund eligibility & Closed routing - Unit Tests', () {
    final now = DateTime(2026, 12, 1, 12, 0);

    RecentOrder makeOrder({
      String channel = 'Dine In',
      String orderStatus = 'COMPLETED',
      String paymentStatus = 'PAID',
      String? ticketStatus = 'HANDED_OVER',
    }) {
      return RecentOrder(
        id: _orderIdPaidCompleted,
        orderCode: 'ORD-00010',
        ticketNumber: 'T-010',
        channel: channel,
        tableOrPickup: 'Table 3',
        tab: resolveOrderTab(
          orderStatus: orderStatus,
          paymentStatus: paymentStatus,
          ticketStatus: ticketStatus,
        ),
        orderStatus: orderStatus,
        ticketStatus: ticketStatus,
        statusLabel: buildOrderStatusLabel(
          orderStatus: orderStatus,
          ticketStatus: ticketStatus,
        ),
        totalCentavos: 52000,
        paymentStatus: paymentStatus,
        createdAt: now,
        items: const [],
      );
    }

    test('UT-MOB-ORDERS-REFUND-003 eligible only for non-platform PAID orders that are COMPLETED or CANCELLED', () {
      expect(
        makeOrder(
          channel: 'Dine In',
          orderStatus: 'COMPLETED',
          paymentStatus: 'PAID',
        ).isEligibleForRefund,
        isTrue,
      );
      expect(
        makeOrder(
          channel: 'Takeaway',
          orderStatus: 'CANCELLED',
          paymentStatus: 'PAID',
          ticketStatus: 'CANCELLED',
        ).isEligibleForRefund,
        isTrue,
      );

      // Excluded: CONFIRMED / PREPARING
      expect(
        makeOrder(
          orderStatus: 'CONFIRMED',
          paymentStatus: 'PAID',
          ticketStatus: 'QUEUED',
        ).isEligibleForRefund,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'PREPARING',
          paymentStatus: 'PAID',
          ticketStatus: 'PREPARING',
        ).isEligibleForRefund,
        isFalse,
      );

      // Excluded: platform channels (GrabFood / foodpanda)
      expect(
        makeOrder(
          channel: 'GrabFood',
          orderStatus: 'COMPLETED',
          paymentStatus: 'PAID',
        ).isEligibleForRefund,
        isFalse,
      );
      expect(
        makeOrder(
          channel: 'foodpanda',
          orderStatus: 'COMPLETED',
          paymentStatus: 'PAID',
        ).isEligibleForRefund,
        isFalse,
      );
      expect(
        makeOrder(
          channel: 'GrabFood',
          orderStatus: 'CANCELLED',
          paymentStatus: 'PAID',
          ticketStatus: 'CANCELLED',
        ).isEligibleForRefund,
        isFalse,
      );

      // Excluded: UNPAID / REFUNDED / VOIDED / DRAFT
      expect(
        makeOrder(
          orderStatus: 'COMPLETED',
          paymentStatus: 'UNPAID',
        ).isEligibleForRefund,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'COMPLETED',
          paymentStatus: 'REFUNDED',
        ).isEligibleForRefund,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'VOIDED',
          paymentStatus: 'PAID',
          ticketStatus: 'VOIDED',
        ).isEligibleForRefund,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'DRAFT',
          paymentStatus: 'PAID',
          ticketStatus: null,
        ).isEligibleForRefund,
        isFalse,
      );
    });

    test(
      'UT-MOB-ORDERS-REFUND-004 refunded completed orders stay in Closed tab',
      () {
        final refunded = makeOrder(
          orderStatus: 'COMPLETED',
          paymentStatus: 'REFUNDED',
        );
        expect(refunded.tab, RecentOrderTab.closed);
        expect(refunded.isEligibleForClosed, isTrue);
        expect(refunded.isEligibleForPayment, isFalse);
        expect(refunded.isEligibleForRefund, isFalse);
      },
    );
  });

  group('RecentOrdersRepository.refundOrder - Unit Tests', () {
    test('UT-MOB-ORDERS-REFUND-005 calls POST /orders/:orderId/refund with refund_reason and parses refunded_at', () async {
      final adapter = _StubAdapter((options) {
        if (options.method == 'POST' &&
            options.path == '/orders/$_orderIdPaidCompleted/refund') {
          return _jsonResponse(200, {
            'payment_id': 'pay-1',
            'order_id': _orderIdPaidCompleted,
            'refund_reason': 'Wrong order served',
            'refunded_at': '2026-12-01T05:00:00.000Z',
          });
        }
        return _jsonResponse(404, {'message': 'Not found'});
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
        ..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      final refundedAt = await repo.refundOrder(
        orderId: _orderIdPaidCompleted,
        reason: '  Wrong order served  ',
      );
      expect(refundedAt, DateTime.parse('2026-12-01T05:00:00.000Z'));
      expect(adapter.requests.single.method, 'POST');
      expect(
        adapter.requests.single.path,
        '/orders/$_orderIdPaidCompleted/refund',
      );
      expect(adapter.requests.single.data, {
        'refund_reason': 'Wrong order served',
      });
    });

    test('UT-MOB-ORDERS-REFUND-006 surfaces 409 conflict message when already refunded', () async {
      final adapter = _StubAdapter((_) {
        return _jsonResponse(409, {
          'code': 'ORDER_ALREADY_REFUNDED',
          'message': 'Order is already refunded.',
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
        ..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      await expectLater(
        () => repo.refundOrder(
          orderId: _orderIdPaidCompleted,
          reason: 'Duplicate',
        ),
        throwsA(
          isA<RecentOrdersException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having(
                (e) => e.message,
                'message',
                'Order is already refunded.',
              ),
        ),
      );
    });
  });

  group('OrdersScreen Refund Button & Dialog - Widget Tests', () {
    Future<void> pumpOrdersScreen(
      WidgetTester tester, {
      required _StubAdapter adapter,
      UserRole? role,
    }) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
        ..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recentOrdersRepositoryProvider.overrideWithValue(repo),
            initialRoleProvider.overrideWithValue(role),
          ],
          child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    _StubAdapter buildDefaultAdapter({
      ResponseBody Function(RequestOptions)? onRefund,
    }) {
      return _StubAdapter((options) {
        if (options.method == 'GET' && options.path == '/orders') {
          return _jsonResponse(200, {
            'data': [
              _orderJson(
                orderId: _orderIdPaidCompleted,
                orderCode: 'ORD-00010',
                channel: 'DINE_IN',
                status: 'COMPLETED',
                paymentStatus: 'PAID',
                ticketNumber: 'T-010',
                ticketStatus: 'HANDED_OVER',
                tableReference: '3',
              ),
              _orderJson(
                orderId: _orderIdRefunded,
                orderCode: 'ORD-00011',
                channel: 'TAKEAWAY',
                status: 'COMPLETED',
                paymentStatus: 'REFUNDED',
                ticketNumber: 'T-011',
                ticketStatus: 'HANDED_OVER',
              ),
              _orderJson(
                orderId: '44444444-4444-4444-8444-444444444444',
                orderCode: 'ORD-00013',
                channel: 'GRABFOOD',
                status: 'COMPLETED',
                paymentStatus: 'PAID',
                ticketNumber: 'T-013',
                ticketStatus: 'HANDED_OVER',
              ),
              _orderJson(
                orderId: '55555555-5555-4555-8555-555555555555',
                orderCode: 'ORD-00014',
                channel: 'DINE_IN',
                status: 'PREPARING',
                paymentStatus: 'PAID',
                ticketNumber: 'T-014',
                ticketStatus: 'PREPARING',
                tableReference: '6',
              ),
              _orderJson(
                orderId: _orderIdUnpaidOpen,
                orderCode: 'ORD-00012',
                channel: 'DINE_IN',
                status: 'CONFIRMED',
                paymentStatus: 'UNPAID',
                ticketNumber: 'T-012',
                ticketStatus: 'QUEUED',
                tableReference: '5',
              ),
            ],
          });
        }
        if (options.method == 'POST' &&
            options.path == '/orders/$_orderIdPaidCompleted/refund') {
          if (onRefund != null) return onRefund(options);
          return _jsonResponse(200, {
            'payment_id': 'pay-1',
            'order_id': _orderIdPaidCompleted,
            'refund_reason': 'Wrong order served',
            'refunded_at': '2026-12-01T05:00:00.000Z',
          });
        }
        return _jsonResponse(404, {'message': 'Not found'});
      });
    }

    testWidgets(
      'WT-MOB-ORDERS-REFUND-001 shows Refund button for Supervisor on non-platform PAID Closed order, hides on REFUNDED, GrabFood, and PREPARING orders',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(
          tester,
          adapter: adapter,
          role: UserRole.supervisor,
        );

        // On Open tab: T-014 (PAID, PREPARING, Dine In) -> Refund button hidden
        await tester.tap(find.text('T-014'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-refund-button')),
          findsNothing,
        );

        // Switch to Closed tab -> T-010 (PAID, Dine In) is selected -> Refund button visible
        await tester.tap(find.byKey(const Key('recent-orders-tab-closed')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-refund-button')),
          findsOneWidget,
        );

        // Select T-011 (already REFUNDED) -> Refund button hidden, Refunded badge shown
        await tester.tap(find.text('T-011'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-refund-button')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('detail-payment-badge-refunded')),
          findsOneWidget,
        );

        // Select T-013 (PAID, GrabFood) -> Refund button hidden
        await tester.tap(find.text('T-013'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-refund-button')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-REFUND-002 hides Refund button for Cashier Staff and Void button for Manager',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(
          tester,
          adapter: adapter,
          role: UserRole.cashierStaff,
        );

        await tester.tap(find.byKey(const Key('recent-orders-tab-closed')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-refund-button')),
          findsNothing,
        );

        // Manager cannot see Void button even on an unpaid queued Dine In order
        await pumpOrdersScreen(
          tester,
          adapter: adapter,
          role: UserRole.manager,
        );
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-REFUND-003 validates required reason, submits refund, updates badge to Refunded, and shows toast',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(
          tester,
          adapter: adapter,
          role: UserRole.supervisor,
        );

        await tester.tap(find.byKey(const Key('recent-orders-tab-closed')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('order-detail-refund-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('refund-order-confirm-dialog')),
          findsOneWidget,
        );

        // Blank reason shows validation error and does not call API
        await tester.tap(
          find.byKey(const ValueKey('refund-order-confirm-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('refund-order-reason-error')),
          findsOneWidget,
        );
        expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);

        // Enter reason and confirm
        await tester.enterText(
          find.byKey(const ValueKey('refund-order-reason-field')),
          'Wrong order served',
        );
        await tester.tap(
          find.byKey(const ValueKey('refund-order-confirm-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('refund-order-confirm-dialog')),
          findsNothing,
        );
        expect(
          find.text('Payment for order ORD-00010 has been refunded.'),
          findsOneWidget,
        );
        // Order remains in Closed tab, badge flips to Refunded, button hides
        expect(find.text('T-010'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('detail-payment-badge-refunded')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('order-detail-refund-button')),
          findsNothing,
        );
      },
    );
  });
}
