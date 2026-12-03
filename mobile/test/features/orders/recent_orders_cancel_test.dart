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

const _orderIdVoidable = '11111111-1111-4111-8111-111111111111';
const _orderIdPreparing = '22222222-2222-4222-8222-222222222222';
const _orderIdGrab = '33333333-3333-4333-8333-333333333333';
const _orderIdCompleted = '44444444-4444-4444-8444-444444444444';

Map<String, dynamic> _orderJson({
  required String orderId,
  required String orderCode,
  required String channel,
  required String status,
  required String paymentStatus,
  required String ticketNumber,
  required String ticketStatus,
  String? tableReference,
  String? externalReference,
  String? cancellationReason,
}) {
  return {
    'order_id': orderId,
    'order_number': 1,
    'order_code': orderCode,
    'order_date': '2026-12-01T00:00:00.000Z',
    'brand_id': '99999999-9999-4999-8999-999999999999',
    'order_channel': channel,
    'table_reference': tableReference,
    'external_order_reference': externalReference,
    'status': status,
    'payment_status': paymentStatus,
    'cancellation_reason': cancellationReason,
    'total': '450.00',
    'subtotal': '450.00',
    'confirmed_at': '2026-12-01T04:05:00.000Z',
    'created_at': '2026-12-01T04:00:00.000Z',
    'modified_at': '2026-12-01T04:15:00.000Z',
    'order_items_order': [
      {
        'order_item_id': '77777777-7777-4777-8777-777777777777',
        'order_id': orderId,
        'menu_item_id': '88888888-8888-4888-8888-888888888888',
        'item_name': 'Spicy Glazed Wings',
        'quantity': 1,
        'unit_price': '450.00',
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

  group('RecentOrder cancel eligibility - Unit Tests', () {
    final now = DateTime(2026, 12, 1, 12, 0);

    RecentOrder makeOrder({
      String channel = 'Dine In',
      String orderStatus = 'PREPARING',
      String? ticketStatus = 'PREPARING',
      String statusLabel = 'Preparing in kitchen',
      String paymentStatus = 'UNPAID',
    }) {
      return RecentOrder(
        id: _orderIdPreparing,
        orderCode: 'ORD-00002',
        ticketNumber: 'T-002',
        channel: channel,
        tableOrPickup: 'Table 5',
        tab: resolveOrderTab(
          orderStatus: orderStatus,
          paymentStatus: paymentStatus,
          ticketStatus: ticketStatus,
        ),
        orderStatus: orderStatus,
        ticketStatus: ticketStatus,
        statusLabel: statusLabel,
        totalCentavos: 45000,
        paymentStatus: paymentStatus,
        createdAt: now,
        items: const [],
      );
    }

    test('UT-MOB-ORDERS-CANCEL-001 eligible for PREPARING, QC, REWORKING, READY, and platform CONFIRMED orders', () {
      expect(
        makeOrder(
          orderStatus: 'PREPARING',
          ticketStatus: 'PREPARING',
        ).isEligibleForCancel,
        isTrue,
      );
      expect(
        makeOrder(
          orderStatus: 'PREPARING',
          ticketStatus: 'FOR_CHECKING',
        ).isEligibleForCancel,
        isTrue,
      );
      expect(
        makeOrder(
          orderStatus: 'PREPARING',
          ticketStatus: 'REWORKING',
        ).isEligibleForCancel,
        isTrue,
      );
      expect(
        makeOrder(
          orderStatus: 'PREPARING',
          ticketStatus: 'READY',
        ).isEligibleForCancel,
        isTrue,
      );
      expect(
        makeOrder(
          channel: 'GrabFood',
          orderStatus: 'CONFIRMED',
          ticketStatus: 'QUEUED',
          paymentStatus: 'PAID',
        ).isEligibleForCancel,
        isTrue,
      );
    });

    test('UT-MOB-ORDERS-CANCEL-002 ineligible for COMPLETED, HANDED_OVER, CANCELLED, VOIDED, or DRAFT orders', () {
      expect(
        makeOrder(
          orderStatus: 'COMPLETED',
          ticketStatus: 'HANDED_OVER',
          statusLabel: 'Completed',
        ).isEligibleForCancel,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'PREPARING',
          ticketStatus: 'HANDED_OVER',
        ).isEligibleForCancel,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'CANCELLED',
          ticketStatus: 'CANCELLED',
          statusLabel: 'Cancelled',
        ).isEligibleForCancel,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'VOIDED',
          ticketStatus: 'VOIDED',
          statusLabel: 'Voided',
        ).isEligibleForCancel,
        isFalse,
      );
      expect(
        makeOrder(
          orderStatus: 'DRAFT',
          ticketStatus: null,
          statusLabel: 'Draft',
        ).isEligibleForCancel,
        isFalse,
      );
    });
  });

  group('RecentOrdersRepository.cancelOrder - Unit Tests', () {
    test('UT-MOB-ORDERS-CANCEL-003 calls POST /orders/:orderId/cancel with cancellation_reason and parses cancelled order', () async {
      final adapter = _StubAdapter((options) {
        if (options.method == 'POST' &&
            options.path == '/orders/$_orderIdPreparing/cancel') {
          return _jsonResponse(
            200,
            _orderJson(
              orderId: _orderIdPreparing,
              orderCode: 'ORD-00002',
              channel: 'TAKEAWAY',
              status: 'CANCELLED',
              paymentStatus: 'UNPAID',
              ticketNumber: 'T-002',
              ticketStatus: 'CANCELLED',
              cancellationReason: 'Customer left',
            ),
          );
        }
        return _jsonResponse(404, {'message': 'Not found'});
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
        ..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      final result = await repo.cancelOrder(
        orderId: _orderIdPreparing,
        reason: '  Customer left  ',
      );
      expect(result.isCancelled, isTrue);
      expect(result.tab, RecentOrderTab.closed);
      expect(result.cancellationReason, 'Customer left');
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, '/orders/$_orderIdPreparing/cancel');
      expect(adapter.requests.single.data, {
        'cancellation_reason': 'Customer left',
      });
    });
  });

  group('OrdersScreen Cancel Button & Dialog - Widget Tests', () {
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
      ResponseBody Function(RequestOptions)? onCancel,
    }) {
      return _StubAdapter((options) {
        if (options.method == 'GET' && options.path == '/orders') {
          return _jsonResponse(200, {
            'data': [
              _orderJson(
                orderId: _orderIdPreparing,
                orderCode: 'ORD-00002',
                channel: 'TAKEAWAY',
                status: 'PREPARING',
                paymentStatus: 'UNPAID',
                ticketNumber: 'T-002',
                ticketStatus: 'PREPARING',
              ),
              _orderJson(
                orderId: _orderIdVoidable,
                orderCode: 'ORD-00001',
                channel: 'DINE_IN',
                status: 'CONFIRMED',
                paymentStatus: 'UNPAID',
                ticketNumber: 'T-001',
                ticketStatus: 'QUEUED',
                tableReference: '4',
              ),
              _orderJson(
                orderId: _orderIdGrab,
                orderCode: 'ORD-00003',
                channel: 'GRABFOOD',
                status: 'CONFIRMED',
                paymentStatus: 'PAID',
                ticketNumber: 'T-003',
                ticketStatus: 'QUEUED',
                externalReference: 'GF-1234',
              ),
              _orderJson(
                orderId: _orderIdCompleted,
                orderCode: 'ORD-00004',
                channel: 'DINE_IN',
                status: 'COMPLETED',
                paymentStatus: 'UNPAID',
                ticketNumber: 'T-004',
                ticketStatus: 'HANDED_OVER',
                tableReference: '2',
              ),
            ],
          });
        }
        if (options.method == 'POST' &&
            options.path == '/orders/$_orderIdPreparing/cancel') {
          if (onCancel != null) return onCancel(options);
          final body = options.data as Map?;
          return _jsonResponse(
            200,
            _orderJson(
              orderId: _orderIdPreparing,
              orderCode: 'ORD-00002',
              channel: 'TAKEAWAY',
              status: 'CANCELLED',
              paymentStatus: 'UNPAID',
              ticketNumber: 'T-002',
              ticketStatus: 'CANCELLED',
              cancellationReason: body?['cancellation_reason']?.toString(),
            ),
          );
        }
        return _jsonResponse(404, {'message': 'Not found'});
      });
    }

    testWidgets(
      'WT-MOB-ORDERS-CANCEL-001 shows Cancel button for Supervisor on Preparing/GrabFood orders, Void on queued unpaid order, hidden for Cashier',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(
          tester,
          adapter: adapter,
          role: UserRole.supervisor,
        );

        // Selected order is T-002 (PREPARING) -> Cancel button visible, Void hidden
        expect(
          find.byKey(const ValueKey('order-detail-cancel-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsNothing,
        );

        // Select T-001 (QUEUED, UNPAID, Dine In) -> Void visible, Cancel hidden
        await tester.tap(find.text('T-001'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('order-detail-cancel-button')),
          findsNothing,
        );

        // Select T-003 (GrabFood, PAID) -> Cancel visible, Void hidden
        await tester.tap(find.text('T-003'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-cancel-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsNothing,
        );

        // Select T-004 (Completed, Unpaid, in merged Open tab) -> Cancel hidden
        await tester.tap(find.text('T-004'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-cancel-button')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-CANCEL-002 hides Cancel button for Cashier Staff',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(
          tester,
          adapter: adapter,
          role: UserRole.cashierStaff,
        );

        // T-002 (PREPARING) -> Cancel hidden for cashier
        expect(
          find.byKey(const ValueKey('order-detail-cancel-button')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsNothing,
        );

        // T-001 (QUEUED, UNPAID, Dine In) -> Void still visible for cashier
        await tester.tap(find.text('T-001'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-CANCEL-003 validates required reason, submits cancel, moves order to Closed tab, and shows toast',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(
          tester,
          adapter: adapter,
          role: UserRole.supervisor,
        );

        await tester.tap(
          find.byKey(const ValueKey('order-detail-cancel-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('cancel-order-confirm-dialog')),
          findsOneWidget,
        );

        // Submitting empty reason shows validation error and does not call API
        await tester.tap(
          find.byKey(const ValueKey('cancel-order-confirm-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('cancel-order-reason-error')),
          findsOneWidget,
        );
        expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);

        // Enter reason and confirm
        await tester.enterText(
          find.byKey(const ValueKey('cancel-order-reason-field')),
          'Out of stock',
        );
        await tester.tap(
          find.byKey(const ValueKey('cancel-order-confirm-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('cancel-order-confirm-dialog')),
          findsNothing,
        );
        expect(
          find.text('Order ORD-00002 has been cancelled.'),
          findsOneWidget,
        );
        expect(find.text('T-002'), findsNothing);

        // Verify order moved to Closed tab with cancellation reason
        await tester.tap(find.textContaining('Closed'));
        await tester.pumpAndSettle();
        expect(find.text('T-002'), findsOneWidget);
        expect(find.text('Cancellation Reason: Out of stock'), findsOneWidget);
      },
    );
  });
}
