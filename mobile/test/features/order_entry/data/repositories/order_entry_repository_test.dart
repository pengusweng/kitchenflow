import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_step_view.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/order_entry/data/repositories/order_entry_repository.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions options, String? body)
  respond;
  final List<RequestOptions> requests = [];
  final List<String?> bodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    String? body;
    if (requestStream != null) {
      final buffer = <int>[];
      await for (final chunk in requestStream) {
        buffer.addAll(chunk);
      }
      body = utf8.decode(buffer);
    }

    requests.add(options);
    bodies.add(body);
    return respond(options, body);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object? body, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

const _orderUuid = '11111111-1111-4111-8111-111111111111';

void main() {
  final sampleItem = MenuItem(
    id: 'samgyupsal-bowl',
    name: 'Samgyupsal Rice Bowl',
    description: 'Pork belly over rice',
    pricesCentavos: const {MenuChannel.dineIn: 22000},
  );

  group('OrderEntryRepository', () {
    test('UT-MOB-ORDER-ENTRY-REPO-001 createOrder posts to /orders without order_id in body and without brandId', () async {
      late RequestOptions capturedOptions;
      late Map<String, dynamic> capturedBody;

      final adapter = _FakeAdapter((options, body) async {
        capturedOptions = options;
        capturedBody = jsonDecode(body!) as Map<String, dynamic>;
        return _json({
          'order_id': _orderUuid,
          'order_code': 'ORD-2026-001',
          'order_number': 1,
          'status': 'DRAFT',
        }, status: 201);
      });

      final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl))
        ..httpClientAdapter = adapter;
      final repo = OrderEntryRepository(dio);

      final line = CartLine(id: 'line-1', item: sampleItem, quantity: 2);
      final res = await repo.createOrder(
        channel: MenuChannel.dineIn,
        lines: [line],
        reference: 'Table 5',
      );

      expect(capturedOptions.path, '/orders');
      expect(capturedOptions.method, 'POST');
      expect(capturedBody.containsKey('order_id'), isFalse);
      expect(capturedBody['order_channel'], 'DINE_IN');
      expect(capturedBody['table_reference'], 'Table 5');
      expect(res['order_id'], _orderUuid);
    });

    test('UT-MOB-ORDER-ENTRY-REPO-002 confirmOrder posts to /orders/:orderId/confirm without brandId', () async {
      late RequestOptions capturedOptions;

      final adapter = _FakeAdapter((options, body) async {
        capturedOptions = options;
        return _json({
          'order_id': _orderUuid,
          'status': 'CONFIRMED',
          'payment_method': 'CASH',
          'payment_status': 'UNPAID',
        });
      });

      final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl))
        ..httpClientAdapter = adapter;
      final repo = OrderEntryRepository(dio);

      final res = await repo.confirmOrder(
        orderId: _orderUuid,
        paymentMethod: 'CASH',
        paymentStatus: 'UNPAID',
      );

      expect(capturedOptions.path, '/orders/$_orderUuid/confirm');
      expect(capturedOptions.method, 'POST');
      expect(res['status'], 'CONFIRMED');
    });

    test('UT-MOB-ORDER-ENTRY-REPO-003 confirmOrder handles 409 ORDER_NOT_CONFIRMABLE by refetching via GET /orders/:orderId', () async {
      var callIndex = 0;
      final adapter = _FakeAdapter((options, body) async {
        callIndex++;
        if (callIndex == 1) {
          // Repeat confirm returns 409 ORDER_NOT_CONFIRMABLE without order body
          return _json({
            'code': 'ORDER_NOT_CONFIRMABLE',
            'message': 'Order status must be draft to confirm the order.',
          }, status: 409);
        } else {
          // GET /orders/:orderId returns the confirmed order
          return _json({
            'order_id': _orderUuid,
            'status': 'CONFIRMED',
            'order_code': 'ORD-2026-001',
          });
        }
      });

      final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl))
        ..httpClientAdapter = adapter;
      final repo = OrderEntryRepository(dio);

      final res = await repo.confirmOrder(orderId: _orderUuid);

      expect(adapter.requests.length, 2);
      expect(adapter.requests[0].method, 'POST');
      expect(adapter.requests[0].path, '/orders/$_orderUuid/confirm');
      expect(adapter.requests[1].method, 'GET');
      expect(adapter.requests[1].path, '/orders/$_orderUuid');
      expect(res['order_id'], _orderUuid);
      expect(res['status'], 'CONFIRMED');
    });

    test('UT-MOB-ORDER-ENTRY-REPO-004 cancelDraftOrder posts to /orders/:orderId/cancel with optional reason and without brandId', () async {
      late RequestOptions capturedOptions;
      Map<String, dynamic>? capturedBody;

      final adapter = _FakeAdapter((options, body) async {
        capturedOptions = options;
        if (body != null && body.isNotEmpty) {
          capturedBody = jsonDecode(body) as Map<String, dynamic>;
        }
        return _json({'order_id': _orderUuid, 'status': 'CANCELLED'});
      });

      final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl))
        ..httpClientAdapter = adapter;
      final repo = OrderEntryRepository(dio);

      // 1. Without reason
      await repo.cancelDraftOrder(orderId: _orderUuid);
      expect(capturedOptions.path, '/orders/$_orderUuid/cancel');
      expect(capturedOptions.method, 'POST');
      expect(
        capturedBody?.containsKey('cancellation_reason') ?? false,
        isFalse,
      );

      // 2. With reason
      await repo.cancelDraftOrder(
        orderId: _orderUuid,
        cancellationReason: 'Customer changed mind',
      );
      expect(capturedBody?['cancellation_reason'], 'Customer changed mind');
    });

    test('UT-MOB-ORDER-ENTRY-REPO-005 UserRole canCancelOrder allows supervisors and superadmins but rejects cashiers', () {
      expect(UserRole.supervisor.canCancelOrder, isTrue);
      expect(UserRole.superadmin.canCancelOrder, isTrue);
      expect(UserRole.cashierStaff.canCancelOrder, isFalse);
      expect(UserRole.kitchenStaff.canCancelOrder, isFalse);
      expect(UserRole.kitchenHead.canCancelOrder, isFalse);
    });

    testWidgets(
      'WT-MOB-ORDER-ENTRY-REPO-001 ReviewOrderStepView shows Void order button for Cashier Staff and Supervisor, hides for Kitchen Staff',
      (tester) async {
        final sampleBrand = const AssignedBrand(
          id: 'brand-gc',
          code: 'GC',
          name: 'Gamcheon',
        );

        // 1. Cashier role: Void order button is visible
        final cashierContainer = ProviderContainer(
          overrides: [
            initialRoleProvider.overrideWithValue(UserRole.cashierStaff),
            assignedBrandsProvider.overrideWithValue([sampleBrand]),
            activeBrandProvider.overrideWith(
              () => FakeActiveBrandNotifier(sampleBrand),
            ),
          ],
        );
        addTearDown(cashierContainer.dispose);
        cashierContainer.read(cartProvider.notifier).add(sampleItem);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: cashierContainer,
            child: MaterialApp(
              home: Scaffold(body: ReviewOrderStepView(onConfirm: () {})),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Confirm and send'), findsOneWidget);
        expect(find.byKey(const ValueKey('void-order-button')), findsOneWidget);

        // 2. Supervisor role: Void order button is visible
        final supervisorContainer = ProviderContainer(
          overrides: [
            initialRoleProvider.overrideWithValue(UserRole.supervisor),
            assignedBrandsProvider.overrideWithValue([sampleBrand]),
            activeBrandProvider.overrideWith(
              () => FakeActiveBrandNotifier(sampleBrand),
            ),
          ],
        );
        addTearDown(supervisorContainer.dispose);
        supervisorContainer.read(cartProvider.notifier).add(sampleItem);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: supervisorContainer,
            child: MaterialApp(
              home: Scaffold(body: ReviewOrderStepView(onConfirm: () {})),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Confirm and send'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('void-order-button')),
          findsOneWidget,
        );

        // 3. Kitchen role: Void order button is hidden
        final kitchenContainer = ProviderContainer(
          overrides: [
            initialRoleProvider.overrideWithValue(UserRole.kitchenStaff),
            assignedBrandsProvider.overrideWithValue([sampleBrand]),
            activeBrandProvider.overrideWith(
              () => FakeActiveBrandNotifier(sampleBrand),
            ),
          ],
        );
        addTearDown(kitchenContainer.dispose);
        kitchenContainer.read(cartProvider.notifier).add(sampleItem);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: kitchenContainer,
            child: MaterialApp(
              home: Scaffold(body: ReviewOrderStepView(onConfirm: () {})),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('void-order-button')), findsNothing);
      },
    );
  });
}

class FakeActiveBrandNotifier extends ActiveBrandNotifier {
  FakeActiveBrandNotifier(this._brand);
  final AssignedBrand _brand;
  @override
  AssignedBrand build() => _brand;
}
