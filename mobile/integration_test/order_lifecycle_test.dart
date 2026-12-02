import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/confirmation_step_view.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/order_details_step_view.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_step_view.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/order_entry/data/repositories/order_entry_repository.dart';

import 'support/kitchen_flow_driver.dart';
import 'support/order_test_driver.dart';

const _orders = '/orders';

Map<String, dynamic> _payload({
  String channel = 'DINE_IN',
  int quantity = 2,
  String? item,
}) => {
  'order_channel': channel,
  if (channel == 'DINE_IN') 'table_reference': 'Integration table',
  if (channel == 'GRABFOOD') ...{
    'merchant_store_reference': 'integration-$orderBrandId',
    'external_order_reference': generateOrderId(),
  },
  'lines': [
    {'menu_item_id': item ?? orderItemId, 'quantity': quantity},
  ],
};

Future<Map<String, dynamic>> _post(
  Dio api,
  String path,
  Map<String, dynamic>? body,
  int status,
) async {
  final response = await api.post<Map<String, dynamic>>(path, data: body);
  expect(response.statusCode, status, reason: '$path: ${response.data}');
  return response.data!;
}

void _assertCode(Map<String, dynamic> order) {
  final number = order['order_number'] as int;
  expect(number, greaterThan(0));
  expect(order['order_code'], 'ORD-${number.toString().padLeft(5, '0')}');
  expect(order['order_date'], isNotNull);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(requireOrderFixtures);

  testWidgets(
    'IT-MOB-ORD-005 POS order continues through kitchen preparation QC rework approval handover and availability',
    (tester) async {
      final container = await loginForOrders(tester);
      await addOrderMenuItem(tester, orderItemId);
      await addOrderMenuItem(tester, orderItemId);
      await fillOrderReference(
        tester,
        'Kitchen lifecycle pickup',
        channel: MenuChannel.takeaway,
      );
      final capture = _observePosts(container.read(dioProvider), _orders);
      final draft = await _reviewDraft(tester, capture);
      final id = draft['order_id'] as String;
      final confirmed = await _confirmFromReview(tester, container, id);
      final ticket = confirmed['kitchen_tickets_order'] as Map;
      await completeKitchenFlow(
        tester,
        container,
        orderId: id,
        ticketId: ticket['kitchen_ticket_id'] as String,
        ticketNumber: ticket['ticket_number'] as String,
        orderCode: confirmed['order_code'] as String,
        persistedOrderItemId:
            confirmed['order_items_order'].single['order_item_id'] as String,
      );
    },
  );

  testWidgets(
    'IT-MOB-ORD-001 UI review creates one draft and confirmation creates one kitchen ticket',
    (tester) async {
      final container = await loginForOrders(tester);
      final api = authenticatedOrderApi(container);
      await addOrderMenuItem(tester, orderItemId);
      await addOrderMenuItem(tester, orderItemId);
      await fillOrderReference(
        tester,
        'Integration pickup',
        channel: MenuChannel.takeaway,
      );
      expect(container.read(cartTotalProvider), 25000);
      final capture = _observePosts(container.read(dioProvider), _orders);
      final draft = await _reviewDraft(tester, capture);
      expect(find.text(formatPeso(25000)), findsWidgets);
      _assertCode(draft);
      final id = draft['order_id'] as String;
      final line = draft['order_items_order'].single;
      expect(line['quantity'], 2);
      expect(decimalToCentavos(line['unit_price']), 12500);
      final confirmed = await _confirmFromReview(tester, container, id);
      expect(confirmed['status'], 'CONFIRMED');
      expect(confirmed['order_code'], draft['order_code']);
      final ticket = confirmed['kitchen_tickets_order'] as Map;
      expect(ticket['order_id'], id);
      expect(ticket['status'], 'QUEUED');
      expect(ticket['ticket_number'], matches(RegExp(r'^T-\d{3,}$')));
      final conflict = await _post(api, '$_orders/$id/confirm', null, 409);
      expect(conflict['code'], 'ORDER_NOT_CONFIRMABLE');
      final saved = await api.get<Map<String, dynamic>>('$_orders/$id');
      expect(saved.statusCode, 200, reason: '${saved.data}');
      expect(
        saved.data!['kitchen_tickets_order']['kitchen_ticket_id'],
        ticket['kitchen_ticket_id'],
      );
      expect(saved.data!['payment_status'], 'UNPAID');
      await orderTap(tester, find.text('New order'));
      expect(container.read(cartProvider), isEmpty);
    },
  );

  testWidgets(
    'IT-MOB-ORD-002 Retrying create issues a new draft with its own order identity',
    (tester) async {
      final api = await loginForOrderApi();
      final payload = _payload();
      final original = await _post(api, _orders, payload, 201);
      final next = await _post(api, _orders, payload, 201);
      expect(next['status'], 'DRAFT');
      expect(next['kitchen_tickets_order'], isNull);
      expect(next['order_id'], isNot(original['order_id']));
      expect(
        next['order_items_order'].single['order_item_id'],
        isNot(original['order_items_order'].single['order_item_id']),
      );
      _assertCode(original);
      _assertCode(next);
      if (next['order_date'] == original['order_date']) {
        expect(next['order_number'], greaterThan(original['order_number']));
        expect(next['order_code'], isNot(original['order_code']));
      }
    },
  );

  testWidgets(
    'IT-MOB-ORD-003 Duplicate platform orders are rejected and the original draft can be confirmed',
    (tester) async {
      final api = await loginForOrderApi();
      final payload = _payload(channel: 'GRABFOOD');
      final original = await _post(api, _orders, payload, 201);
      expect(original['status'], 'DRAFT');
      expect(original['kitchen_tickets_order'], isNull);
      final duplicate = await _post(api, _orders, payload, 409);
      expect(duplicate['code'], 'DUPLICATE_RESOURCE');
      expect(duplicate.containsKey('existing_order'), isFalse);
      final confirmed = await _post(
        api,
        '$_orders/${original['order_id']}/confirm',
        null,
        200,
      );
      expect(confirmed['status'], 'CONFIRMED');
      expect(confirmed['payment_status'], 'PAID');
    },
  );

  testWidgets(
    'IT-MOB-ORD-004 Unavailable items block draft creation and the UI preserves the cart',
    (tester) async {
      final container = await loginForOrders(tester);
      final api = authenticatedOrderApi(container);
      await addOrderMenuItem(tester, orderItemId);
      final payload = _payload(quantity: 1);
      final manager = orderApi();
      String? managerToken;
      var availabilityChanged = false;
      try {
        final login = await _post(manager, '/auth/login', {
          'username': const String.fromEnvironment('POS_MANAGER_USERNAME'),
          'password': const String.fromEnvironment('POS_MANAGER_PASSWORD'),
        }, 200);
        managerToken = login['token'] as String;
        manager.options.headers['Authorization'] = 'Bearer $managerToken';
        final changed = await manager.patch(
          '/menu-items/availability/$orderItemId',
          data: {'availability': false},
        );
        expect(changed.statusCode, 200, reason: '${changed.data}');
        availabilityChanged = true;
        final rejected = await _post(api, _orders, payload, 400);
        expect(rejected['code'], 'UNAVAILABLE_MENU_ITEM');
        final unavailable = await _post(
          api,
          _orders,
          _payload(item: unavailableOrderItemId),
          400,
        );
        expect(unavailable['code'], 'UNAVAILABLE_MENU_ITEM');

        await fillOrderReference(tester, 'Availability test table');
        final capture = _observePosts(container.read(dioProvider), _orders);
        await orderTap(tester, find.text('Review order'));
        await waitForOrderUi(
          tester,
          () => capture.responses.isNotEmpty,
          'server availability rejection',
        );
        expect(capture.responses.single.statusCode, 400);
        expect(find.byType(OrderDetailsStepView), findsOneWidget);
        expect(find.byType(ReviewOrderStepView), findsNothing);
        expect(container.read(cartProvider).single.quantity, 1);
        expect(
          container.read(orderReferenceProvider),
          'Availability test table',
        );
      } finally {
        try {
          if (managerToken != null) {
            try {
              if (availabilityChanged) {
                final restored = await manager.patch(
                  '/menu-items/availability/$orderItemId',
                  data: {'availability': true},
                );
                expect(restored.statusCode, 200, reason: '${restored.data}');
              }
            } finally {
              expect((await manager.post('/auth/logout')).statusCode, 204);
            }
          }
        } finally {
          manager.close(force: true);
        }
      }
    },
  );
}

Future<Map<String, dynamic>> _reviewDraft(
  WidgetTester tester,
  _OrderCapture capture,
) async {
  await orderTap(tester, find.text('Review order'));
  await waitForOrderUi(
    tester,
    () =>
        capture.responses.isNotEmpty &&
        find.byType(ReviewOrderStepView).evaluate().isNotEmpty,
    'UI order review and draft creation',
  );
  expect(capture.requests, hasLength(1));
  expect(
    (capture.requests.single.data as Map).containsKey('order_id'),
    isFalse,
  );
  expect(capture.responses.single.statusCode, 201);
  final draft = capture.responses.single.data as Map<String, dynamic>;
  expect(draft['status'], 'DRAFT');
  expect(draft['kitchen_tickets_order'], isNull);
  return draft;
}

Future<Map<String, dynamic>> _confirmFromReview(
  WidgetTester tester,
  ProviderContainer container,
  String id,
) async {
  final capture = _observePosts(
    container.read(dioProvider),
    '$_orders/$id/confirm',
  );
  final confirmButton = find.byKey(const ValueKey('confirm-and-send-button'));
  await waitForOrderUi(tester, () {
    final elements = confirmButton.evaluate();
    if (elements.isEmpty) return false;
    final widget = elements.first.widget;
    return widget is InkWell && widget.onTap != null;
  }, 'confirm button cooldown to complete');
  final send = find.text('Confirm and send');
  await tester.ensureVisible(send);
  await tester.tap(send);
  await tester.tap(send, warnIfMissed: false);
  await waitForOrderUi(
    tester,
    () =>
        capture.responses.isNotEmpty &&
        find.byType(ConfirmationStepView).evaluate().isNotEmpty,
    'UI confirmation and kitchen ticket',
  );
  expect(
    capture.requests,
    hasLength(1),
    reason: 'Repeated taps must not send multiple confirmation requests.',
  );
  expect(capture.responses.single.statusCode, 200);
  expect(capture.requests.single.data, isNull);
  final confirmed = capture.responses.single.data as Map<String, dynamic>;
  expect(confirmed['status'], 'CONFIRMED');
  expect(
    find.text(confirmed['kitchen_tickets_order']['ticket_number'] as String),
    findsWidgets,
  );
  return confirmed;
}

class _OrderCapture {
  final requests = <RequestOptions>[];
  final responses = <Response<dynamic>>[];
}

// Observe the production Dio traffic without replacing the transport or responses.
_OrderCapture _observePosts(Dio dio, String path) {
  final capture = _OrderCapture();
  bool matches(RequestOptions r) => r.method == 'POST' && r.path == path;
  final observer = InterceptorsWrapper(
    onRequest: (r, handler) {
      if (matches(r)) capture.requests.add(r);
      handler.next(r);
    },
    onResponse: (r, handler) {
      if (matches(r.requestOptions)) capture.responses.add(r);
      handler.next(r);
    },
    onError: (e, handler) {
      if (matches(e.requestOptions) && e.response != null) {
        capture.responses.add(e.response!);
      }
      handler.next(e);
    },
  );
  dio.interceptors.add(observer);
  addTearDown(() => dio.interceptors.remove(observer));
  return capture;
}
