import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/data/repositories/recent_orders_repository.dart';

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

const _brandId = '11111111-1111-4111-8111-111111111111';
const _unpaidOrderId = '22222222-2222-4222-8222-222222222222';

Map<String, dynamic> _buildFullOrderJson({
  required String orderId,
  required String orderCode,
  required String channel,
  required String status,
  required String paymentStatus,
  String? tableReference,
  String? externalReference,
  String? ticketNumber,
  String? ticketStatus,
  String? notes,
  required List<Map<String, dynamic>> items,
}) {
  return {
    'order_id': orderId,
    'order_number': 1,
    'order_code': orderCode,
    'order_date': '2026-11-27T00:00:00.000Z',
    'brand_id': _brandId,
    'created_by_id': '55555555-5555-4555-8555-555555555555',
    'order_channel': channel,
    'merchant_store_reference': externalReference != null ? 'STORE-01' : null,
    'external_order_reference': externalReference,
    'table_reference': tableReference,
    'status': status,
    'payment_status': paymentStatus,
    'notes': notes,
    'cancelled_by_id': null,
    'cancellation_reason': null,
    'cancelled_at': null,
    'confirmed_at': '2026-11-27T04:05:00.000Z',
    'completed_at': status == 'COMPLETED' ? '2026-11-27T04:25:00.000Z' : null,
    'created_at': '2026-11-27T04:00:00.000Z',
    'modified_at': '2026-11-27T04:05:00.000Z',
    'order_items_order': items,
    'kitchen_tickets_order': ticketNumber == null
        ? null
        : {
            'kitchen_ticket_id': '66666666-6666-4666-8666-666666666666',
            'order_id': orderId,
            'order_code': orderCode,
            'ticket_number': ticketNumber,
            'status': ticketStatus ?? 'PREPARING',
            'created_by_id': '55555555-5555-4555-8555-555555555555',
            'created_at': '2026-11-27T04:05:00.000Z',
            'modified_at': '2026-11-27T04:05:00.000Z',
          },
  };
}

void main() {
  test('UT-MOB-ORDERS-REPO-001 fetches summary rows from GET /orders and hydrates line items from GET /orders query params', () async {
    final adapter = _StubAdapter((options) {
      if (options.path == '/orders') {
        if (options.queryParameters['brand_id'] == _brandId) {
          return _jsonResponse(200, {
            'orders': [
              _buildFullOrderJson(
                orderId: _unpaidOrderId,
                orderCode: 'GC-00001',
                channel: 'DINE_IN',
                status: 'PREPARING',
                paymentStatus: 'UNPAID',
                tableReference: '12',
                ticketNumber: 'T-001',
                ticketStatus: 'PREPARING',
                notes: 'Serve hot',
                items: [
                  {
                    'order_item_id': '77777777-7777-4777-8777-777777777777',
                    'order_id': _unpaidOrderId,
                    'menu_item_id': '88888888-8888-4888-8888-888888888888',
                    'item_name': 'Yangnyeom Chicken Boneless',
                    'quantity': 2,
                    'unit_price': '185.00',
                    'notes': 'Extra sauce on the side',
                    'order_item_modifiers_order_item': [
                      {
                        'order_item_modifier_id':
                            '99999999-9999-4999-8999-999999999999',
                        'order_item_id': '77777777-7777-4777-8777-777777777777',
                        'modifier_id': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                        'modifier_name': 'Add Cheese Dip',
                        'additional_price': '25.00',
                      },
                    ],
                  },
                ],
              ),
            ],
            'total': 1,
          });
        }

        return _jsonResponse(200, {
          'data': [
            {
              'order_id': _unpaidOrderId,
              'order_number': 1,
              'order_code': 'GC-00001',
              'order_date': '2026-11-27T00:00:00.000Z',
              'brand_id': _brandId,
              'created_by_id': '55555555-5555-4555-8555-555555555555',
              'order_channel': 'DINE_IN',
              'table_reference': '12',
              'external_order_reference': null,
              'status': 'PREPARING',
              'payment_status': 'UNPAID',
              'notes': 'Serve hot',
              'created_at': '2026-11-27T04:00:00.000Z',
              'modified_at': '2026-11-27T04:05:00.000Z',
              'brand': {'brand_id': _brandId, 'code': 'GC', 'name': 'Gamcheon'},
            },
          ],
          'meta': {
            'page': 1,
            'limit': 50,
            'total': 1,
            'totalPages': 1,
            'counts': {
              'all': 1,
              'DRAFT': 0,
              'CONFIRMED': 0,
              'PREPARING': 1,
              'COMPLETED': 0,
              'CANCELLED': 0,
            },
          },
        });
      }

      if (options.path == '/orders/$_unpaidOrderId') {
        return _jsonResponse(
          200,
          _buildFullOrderJson(
            orderId: _unpaidOrderId,
            orderCode: 'GC-00001',
            channel: 'DINE_IN',
            status: 'PREPARING',
            paymentStatus: 'UNPAID',
            tableReference: '12',
            ticketNumber: 'T-001',
            ticketStatus: 'PREPARING',
            notes: 'Serve hot',
            items: [],
          ),
        );
      }

      return _jsonResponse(404, {'message': 'Not found'});
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final repo = RecentOrdersRepository(dio);

    final orders = await repo.fetchRecentOrders();

    expect(orders, hasLength(1));
    final order = orders.first;
    expect(order.id, _unpaidOrderId);
    expect(order.brandId, _brandId);
    expect(order.brandName, 'Gamcheon');
    expect(order.orderCode, 'GC-00001');
    expect(order.ticketNumber, 'T-001');
    expect(order.channel, 'Dine In');
    expect(order.tableOrPickup, 'Table 12');
    expect(order.tab, RecentOrderTab.open);
    expect(order.statusLabel, 'Preparing in kitchen');
    // 2 * (185.00 + 25.00) = 420.00 PHP = 42000 centavos
    expect(order.totalCentavos, 42000);
    expect(order.items, hasLength(1));
    expect(order.items.first.name, 'Yangnyeom Chicken Boneless');
    expect(order.items.first.modifiers, ['Add Cheese Dip']);
    expect(order.items.first.notes, ['Extra sauce on the side']);
  });

  test('UT-MOB-ORDERS-REPO-002 fetchRecentOrders strictly removes orders with DRAFT status', () async {
    final adapter = _StubAdapter((options) {
      return _jsonResponse(200, {
        'data': [
          _buildFullOrderJson(
            orderId: _unpaidOrderId,
            orderCode: 'GC-00101',
            channel: 'DINE_IN',
            status: 'CONFIRMED',
            paymentStatus: 'UNPAID',
            items: [],
          ),
          _buildFullOrderJson(
            orderId: '99999999-9999-4999-8999-999999999999',
            orderCode: 'GC-DRAFT-99',
            channel: 'DINE_IN',
            status: 'DRAFT',
            paymentStatus: 'UNPAID',
            items: [],
          ),
        ],
      });
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final repo = RecentOrdersRepository(dio);
    final orders = await repo.fetchRecentOrders();

    expect(orders.length, 1);
    expect(orders.first.orderCode, 'GC-00101');
    expect(orders.any((o) => o.isDraft), isFalse);
    expect(orders.any((o) => o.orderCode == 'GC-DRAFT-99'), isFalse);
  });

  test('UT-MOB-ORDERS-REPO-003 fetchBrandOrders sends GET /orders with filters in query params', () async {
    final adapter = _StubAdapter((options) {
      expect(options.path, '/orders');
      expect(options.queryParameters['brand_id'], _brandId);
      expect(options.queryParameters['status'], 'COMPLETED');
      expect(options.queryParameters['order_channel'], 'DINE_IN');
      expect(options.queryParameters['order_date'], '2026-11-27');
      expect(options.queryParameters['page'], 1);
      expect(options.queryParameters['limit'], 20);

      return _jsonResponse(200, {
        'data': [
          _buildFullOrderJson(
            orderId: _unpaidOrderId,
            orderCode: 'GC-00101',
            channel: 'DINE_IN',
            status: 'COMPLETED',
            paymentStatus: 'PAID',
            items: [],
          ),
        ],
      });
    });

    final dio = Dio()..httpClientAdapter = adapter;
    final repo = RecentOrdersRepository(dio);

    final orders = await repo.fetchBrandOrders(
      brandId: _brandId,
      page: 1,
      limit: 20,
      status: 'COMPLETED',
      orderChannel: 'DINE_IN',
      orderDate: '2026-11-27',
    );

    expect(orders, hasLength(1));
    expect(orders.first.orderCode, 'GC-00101');
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.first.path, '/orders');
  });

  test(
    'UT-MOB-ORDERS-REPO-004 fetchOrderDetail sends GET /orders/:orderId',
    () async {
      final adapter = _StubAdapter((options) {
        expect(options.path, '/orders/$_unpaidOrderId');

        return _jsonResponse(
          200,
          _buildFullOrderJson(
            orderId: _unpaidOrderId,
            orderCode: 'GC-00101',
            channel: 'DINE_IN',
            status: 'CONFIRMED',
            paymentStatus: 'UNPAID',
            items: [],
          ),
        );
      });

      final dio = Dio()..httpClientAdapter = adapter;
      final repo = RecentOrdersRepository(dio);

      final order = await repo.fetchOrderDetail(
        brandId: _brandId,
        orderId: _unpaidOrderId,
      );

      expect(order.id, _unpaidOrderId);
      expect(order.orderCode, 'GC-00101');
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.first.path, '/orders/$_unpaidOrderId');
    },
  );
}
