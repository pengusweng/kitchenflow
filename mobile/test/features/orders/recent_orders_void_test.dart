import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/repositories/recent_orders_repository.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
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
    'total': '350.00',
    'subtotal': '350.00',
    'confirmed_at': '2026-12-01T04:05:00.000Z',
    'created_at': '2026-12-01T04:00:00.000Z',
    'modified_at': '2026-12-01T04:05:00.000Z',
    'order_items_order': [
      {
        'order_item_id': '77777777-7777-4777-8777-777777777777',
        'order_id': orderId,
        'menu_item_id': '88888888-8888-4888-8888-888888888888',
        'item_name': 'Crispy Chicken Meal',
        'quantity': 1,
        'unit_price': '350.00',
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

  group('RecentOrder void eligibility & routing - Unit Tests', () {
    final now = DateTime(2026, 12, 1, 12, 0);

    RecentOrder baseOrder({
      String channel = 'Dine In',
      String orderStatus = 'CONFIRMED',
      String? ticketStatus = 'QUEUED',
      String statusLabel = 'Confirmed',
      String paymentStatus = 'UNPAID',
      bool hasLoadedDetails = true,
    }) {
      return RecentOrder(
        id: _orderIdVoidable,
        orderCode: 'ORD-00001',
        ticketNumber: 'T-001',
        channel: channel,
        tableOrPickup: 'Table 4',
        tab: resolveOrderTab(
          orderStatus: orderStatus,
          paymentStatus: paymentStatus,
          ticketStatus: ticketStatus,
        ),
        orderStatus: orderStatus,
        ticketStatus: ticketStatus,
        statusLabel: statusLabel,
        totalCentavos: 35000,
        paymentStatus: paymentStatus,
        createdAt: now,
        items: const [],
        hasLoadedDetails: hasLoadedDetails,
      );
    }

    test('UT-MOB-ORDERS-VOID-001 eligible for unpaid non-platform CONFIRMED orders with QUEUED or ACKNOWLEDGED ticket', () {
      expect(
        baseOrder(channel: 'Dine In', ticketStatus: 'QUEUED').isEligibleForVoid,
        isTrue,
      );
      expect(
        baseOrder(
          channel: 'Takeaway',
          ticketStatus: 'ACKNOWLEDGED',
          statusLabel: 'Acknowledged by kitchen',
        ).isEligibleForVoid,
        isTrue,
      );
    });

    test('UT-MOB-ORDERS-VOID-002 ineligible for platform channels, paid/refunded, preparing+, or unhydrated orders', () {
      // Platform channels
      expect(baseOrder(channel: 'GrabFood').isEligibleForVoid, isFalse);
      expect(baseOrder(channel: 'foodpanda').isEligibleForVoid, isFalse);

      // Payment status
      expect(baseOrder(paymentStatus: 'PAID').isEligibleForVoid, isFalse);
      expect(baseOrder(paymentStatus: 'REFUNDED').isEligibleForVoid, isFalse);

      // Order status
      expect(baseOrder(orderStatus: 'PREPARING').isEligibleForVoid, isFalse);
      expect(baseOrder(orderStatus: 'COMPLETED').isEligibleForVoid, isFalse);
      expect(baseOrder(orderStatus: 'CANCELLED').isEligibleForVoid, isFalse);
      expect(baseOrder(orderStatus: 'VOIDED').isEligibleForVoid, isFalse);

      // Kitchen ticket status
      expect(baseOrder(ticketStatus: 'PREPARING').isEligibleForVoid, isFalse);
      expect(
        baseOrder(ticketStatus: 'FOR_CHECKING').isEligibleForVoid,
        isFalse,
      );
      expect(baseOrder(ticketStatus: 'REWORKING').isEligibleForVoid, isFalse);
      expect(baseOrder(ticketStatus: 'READY').isEligibleForVoid, isFalse);
      expect(baseOrder(ticketStatus: 'HANDED_OVER').isEligibleForVoid, isFalse);
      expect(baseOrder(ticketStatus: 'CANCELLED').isEligibleForVoid, isFalse);
      expect(baseOrder(ticketStatus: 'VOIDED').isEligibleForVoid, isFalse);

      // Unhydrated summary row (missing kitchen ticket status)
      expect(
        baseOrder(
          ticketStatus: null,
          hasLoadedDetails: false,
        ).isEligibleForVoid,
        isFalse,
      );

      // Hydrated without ticketStatus but statusLabel indicates READY
      expect(
        baseOrder(
          ticketStatus: null,
          hasLoadedDetails: true,
          statusLabel: 'Ready for handover',
        ).isEligibleForVoid,
        isFalse,
      );
    });

    test('UT-MOB-ORDERS-VOID-003 VOIDED orders route to Closed tab with Voided label and are excluded from Open tab', () {
      expect(
        resolveOrderTab(
          orderStatus: 'VOIDED',
          paymentStatus: 'UNPAID',
          ticketStatus: 'VOIDED',
        ),
        RecentOrderTab.closed,
      );
      expect(
        buildOrderStatusLabel(orderStatus: 'VOIDED', ticketStatus: 'VOIDED'),
        'Voided',
      );

      final voided = baseOrder(
        orderStatus: 'VOIDED',
        ticketStatus: 'VOIDED',
        statusLabel: 'Voided',
      );
      expect(voided.isVoided, isTrue);
      expect(voided.isEligibleForClosed, isTrue);
      expect(voided.isEligibleForVoid, isFalse);

      final openState = RecentOrdersState(
        orders: [voided],
        selectedTab: RecentOrderTab.open,
      );
      expect(openState.filteredOrders, isEmpty);
      expect(openState.countForTab(RecentOrderTab.open), 0);
      expect(openState.countForTab(RecentOrderTab.closed), 1);

      final closedState = openState.copyWith(
        selectedTab: RecentOrderTab.closed,
      );
      expect(closedState.filteredOrders, hasLength(1));
      expect(closedState.filteredOrders.first.statusLabel, 'Voided');
    });
  });

  group('RecentOrdersRepository.voidOrder - Unit Tests', () {
    test('UT-MOB-ORDERS-VOID-004 calls POST /orders/:orderId/void and parses voided order', () async {
      final adapter = _StubAdapter((options) {
        if (options.method == 'POST' &&
            options.path == '/orders/$_orderIdVoidable/void') {
          return _jsonResponse(
            200,
            _orderJson(
              orderId: _orderIdVoidable,
              orderCode: 'ORD-00001',
              channel: 'DINE_IN',
              status: 'VOIDED',
              paymentStatus: 'UNPAID',
              ticketNumber: 'T-001',
              ticketStatus: 'VOIDED',
              tableReference: '4',
            ),
          );
        }
        return _jsonResponse(404, {'message': 'Not found'});
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
        ..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      final result = await repo.voidOrder(orderId: _orderIdVoidable);
      expect(result.isVoided, isTrue);
      expect(result.tab, RecentOrderTab.closed);
      expect(result.statusLabel, 'Voided');
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, '/orders/$_orderIdVoidable/void');
    });

    test('UT-MOB-ORDERS-VOID-005 surfaces backend conflict message on 409', () async {
      final adapter = _StubAdapter((options) {
        return _jsonResponse(409, {
          'code': 'KITCHEN_TICKET_INVALID_STATUS',
          'message':
              'Kitchen ticket cannot be voided since it is already PREPARING.',
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
        ..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      await expectLater(
        () => repo.voidOrder(orderId: _orderIdVoidable),
        throwsA(
          isA<RecentOrdersException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having(
                (e) => e.message,
                'message',
                'Kitchen ticket cannot be voided since it is already PREPARING.',
              ),
        ),
      );
    });
  });

  group('OrdersScreen Void Button & Confirmation Dialog - Widget Tests', () {
    Future<void> pumpOrdersScreen(
      WidgetTester tester, {
      required _StubAdapter adapter,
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
          overrides: [recentOrdersRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    _StubAdapter buildDefaultAdapter({
      ResponseBody Function(RequestOptions)? onVoid,
    }) {
      return _StubAdapter((options) {
        if (options.method == 'GET' && options.path == '/orders') {
          return _jsonResponse(200, {
            'data': [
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
                orderId: _orderIdPreparing,
                orderCode: 'ORD-00002',
                channel: 'TAKEAWAY',
                status: 'PREPARING',
                paymentStatus: 'UNPAID',
                ticketNumber: 'T-002',
                ticketStatus: 'PREPARING',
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
            options.path == '/orders/$_orderIdVoidable/void') {
          if (onVoid != null) return onVoid(options);
          return _jsonResponse(
            200,
            _orderJson(
              orderId: _orderIdVoidable,
              orderCode: 'ORD-00001',
              channel: 'DINE_IN',
              status: 'VOIDED',
              paymentStatus: 'UNPAID',
              ticketNumber: 'T-001',
              ticketStatus: 'VOIDED',
              tableReference: '4',
            ),
          );
        }
        return _jsonResponse(404, {'message': 'Not found'});
      });
    }

    testWidgets(
      'WT-MOB-ORDERS-VOID-001 shows Void button only for eligible Open orders, hidden for Preparing/GrabFood/For Payment',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(tester, adapter: adapter);

        // Selected order is ORD-00001 (Dine In, CONFIRMED, UNPAID, QUEUED) -> Void button visible
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsOneWidget,
        );

        // Select Preparing order -> Void button hidden
        await tester.tap(find.text('T-002'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsNothing,
        );

        // Select GrabFood order -> Void button hidden
        await tester.tap(find.text('T-003'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsNothing,
        );

        // Switch to For Payment tab -> Void button hidden, Proceed to Payment visible
        await tester.tap(find.textContaining('For Payment'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('order-detail-void-button')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('order-detail-checkout-button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-VOID-002 cancelling confirmation popup does not void the order',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(tester, adapter: adapter);

        await tester.tap(
          find.byKey(const ValueKey('order-detail-void-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('void-order-confirm-dialog')),
          findsOneWidget,
        );
        expect(find.text('Void Order ORD-00001?'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('void-order-cancel-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('void-order-confirm-dialog')),
          findsNothing,
        );
        expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
        // Order remains in Open tab
        expect(find.text('T-001'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-VOID-003 confirming void calls API, moves order to Closed tab, and shows toast',
      (tester) async {
        final adapter = buildDefaultAdapter();
        await pumpOrdersScreen(tester, adapter: adapter);

        await tester.tap(
          find.byKey(const ValueKey('order-detail-void-button')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('void-order-confirm-button')),
        );
        await tester.pumpAndSettle();

        // Dialog closed and POST /void called
        expect(
          find.byKey(const ValueKey('void-order-confirm-dialog')),
          findsNothing,
        );
        expect(
          adapter.requests.where(
            (r) =>
                r.method == 'POST' &&
                r.path == '/orders/$_orderIdVoidable/void',
          ),
          hasLength(1),
        );

        // Success toast shown
        expect(find.text('Order ORD-00001 has been voided.'), findsOneWidget);

        // Removed from Open tab
        expect(find.text('T-001'), findsNothing);

        // Present in Closed tab with Voided status
        await tester.tap(find.textContaining('Closed'));
        await tester.pumpAndSettle();
        expect(find.text('T-001'), findsOneWidget);
        expect(find.text('Voided'), findsWidgets);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-VOID-004 displays inline error in dialog when void API fails',
      (tester) async {
        final adapter = buildDefaultAdapter(
          onVoid: (_) => _jsonResponse(409, {
            'code': 'KITCHEN_TICKET_INVALID_STATUS',
            'message': 'Kitchen ticket cannot be voided since it is already PREPARING.',
          }),
        );
        await pumpOrdersScreen(tester, adapter: adapter);

        await tester.tap(
          find.byKey(const ValueKey('order-detail-void-button')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('void-order-confirm-button')),
        );
        await tester.pumpAndSettle();

        // Dialog stays open with inline error banner
        expect(
          find.byKey(const ValueKey('void-order-confirm-dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('void-order-error-banner')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Kitchen ticket cannot be voided since it is already PREPARING.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
