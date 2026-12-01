import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/repositories/recent_orders_repository.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_detail_pane.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';

typedef _Handler = ResponseBody Function(RequestOptions options);

class _TestStubAdapter implements HttpClientAdapter {
  _TestStubAdapter(this._handler);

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

void main() {
  group('Recent Orders Detail & Price Hydration', () {
    const testOrderId = '12345678-1234-4234-8234-123456789abc';

    test('UT-MOB-ORDERS-DETAIL-001 parses summary order row without brandId and reads total from JSON', () {
      final summaryJson = {
        'order_id': testOrderId,
        'order_code': 'GC-00999',
        'status': 'CONFIRMED',
        'payment_status': 'PAID',
        'subtotal': '500.00',
        'total': '450.00',
        'order_channel': 'DINE_IN',
        'table_reference': '5',
        'created_at': '2026-11-30T12:00:00.000Z',
      };

      final order = RecentOrder.fromApiJson(summaryJson);
      expect(order.id, testOrderId);
      expect(order.brandId, '');
      expect(order.orderCode, 'GC-00999');
      expect(order.hasLoadedDetails, isFalse);
      expect(order.items, isEmpty);
      // Total should be 450.00 PHP = 45000 centavos even before items are fetched
      expect(order.totalCentavos, 45000);
      expect(order.subtotalCentavos, 50000);
    });

    test('UT-MOB-ORDERS-DETAIL-002 parses detailed order with item_name and unit_price', () {
      final detailJson = {
        'order_id': testOrderId,
        'order_code': 'GC-00999',
        'status': 'CONFIRMED',
        'payment_status': 'PAID',
        'subtotal': '450.00',
        'total': '450.00',
        'order_channel': 'DINE_IN',
        'order_items_order': [
          {
            'order_item_id': 'item-111',
            'menu_item_id': 'menu-111',
            'item_name': 'Soy Garlic Chicken',
            'quantity': 2,
            'unit_price': '200.00',
            'order_item_modifiers_order_item': [
              {
                'order_item_modifier_id': 'mod-1',
                'modifier_name': 'Extra Rice',
                'additional_price': '25.00',
              },
            ],
            'notes': 'Extra crispy',
          },
        ],
      };

      final order = RecentOrder.fromApiJson(detailJson);
      expect(order.hasLoadedDetails, isTrue);
      expect(order.items, hasLength(1));
      final item = order.items.first;
      expect(item.name, 'Soy Garlic Chicken');
      expect(item.quantity, 2);
      expect(item.unitPriceCentavos, 20000);
      expect(item.modifierPriceCentavos, 2500);
      expect(item.modifiers, ['Extra Rice']);
      expect(item.notes, ['Extra crispy']);
      // 2 * (200 + 25) = 450.00 PHP = 45000 centavos
      expect(order.totalCentavos, 45000);
    });

    testWidgets(
      'WT-MOB-ORDERS-DETAIL-001 RecentOrderDetailPane shows loading indicator when not loaded and items list when loaded',
      (tester) async {
        final summaryOrder = RecentOrder(
          id: testOrderId,
          orderCode: 'GC-00999',
          ticketNumber: 'T-999',
          channel: 'Dine In',
          tableOrPickup: 'Table 5',
          tab: RecentOrderTab.open,
          statusLabel: 'Confirmed',
          totalCentavos: 45000,
          createdAt: DateTime(2026, 11, 30, 12, 0),
          items: const [],
          hasLoadedDetails: false,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: counterTheme,
            home: Scaffold(body: RecentOrderDetailPane(order: summaryOrder)),
          ),
        );
        await tester.pump();

        // Displays grand total from summary
        expect(find.text('₱450.00'), findsNWidgets(2)); // Hero + receipt
        // Loading indicator for items is shown
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        final detailedOrder = summaryOrder.copyWith(
          hasLoadedDetails: true,
          items: const [
            RecentOrderItem(
              id: 'item-111',
              menuItemId: 'menu-111',
              name: 'Soy Garlic Chicken',
              quantity: 2,
              unitPriceCentavos: 20000,
              modifiers: ['Extra Rice'],
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: counterTheme,
            home: Scaffold(body: RecentOrderDetailPane(order: detailedOrder)),
          ),
        );
        await tester.pumpAndSettle();

        // Loading indicator is gone and items are rendered
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Soy Garlic Chicken'), findsOneWidget);
        expect(find.text('2 × ₱200.00'), findsOneWidget);
        expect(find.text('- Extra Rice'), findsOneWidget);
      },
    );

    test('UT-MOB-ORDERS-DETAIL-003 RecentOrdersNotifier hydrates order details for multi-brand orders without brandId', () async {
      final adapter = _TestStubAdapter((options) {
        if (options.path == '/orders') {
          return _jsonResponse(200, {
            'data': [
              {
                'order_id': testOrderId,
                'order_number': 101,
                'order_code': 'ORD-00101',
                'order_channel': 'DINE_IN',
                'status': 'CONFIRMED',
                'payment_status': 'PAID',
                'subtotal': '300.00',
                'total': '300.00',
                'table_reference': '12',
                'created_at': '2026-11-30T10:00:00.000Z',
              },
            ],
            'meta': {
              'page': 1,
              'limit': 50,
              'total': 1,
              'totalPages': 1,
              'counts': {'all': 1, 'CONFIRMED': 1},
            },
          });
        }

        if (options.path == '/orders/$testOrderId') {
          return _jsonResponse(200, {
            'order_id': testOrderId,
            'order_number': 101,
            'order_code': 'ORD-00101',
            'order_channel': 'DINE_IN',
            'status': 'CONFIRMED',
            'payment_status': 'PAID',
            'subtotal': '300.00',
            'total': '300.00',
            'table_reference': '12',
            'created_at': '2026-11-30T10:00:00.000Z',
            'order_items_order': [
              {
                'order_item_id': 'item-abc',
                'menu_item_id': 'menu-abc',
                'item_name': 'Crispy Chicken Wings',
                'quantity': 1,
                'unit_price': '300.00',
                'order_item_modifiers_order_item': [],
              },
            ],
          });
        }

        return _jsonResponse(404, {'message': 'Not found'});
      });

      final dio = Dio()..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      final container = ProviderContainer(
        overrides: [recentOrdersRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container
          .read(recentOrdersProvider.notifier)
          .loadOrders(force: true);
      // Wait for async microtask hydration
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final state = container.read(recentOrdersProvider);
      expect(state.orders, hasLength(1));
      final selected = state.selectedOrder;
      expect(selected, isNotNull);
      expect(selected!.id, testOrderId);
      expect(selected.hasLoadedDetails, isTrue);
      expect(selected.items, hasLength(1));
      expect(selected.items.first.name, 'Crispy Chicken Wings');
      expect(selected.totalCentavos, 30000);
    });
  });
}
