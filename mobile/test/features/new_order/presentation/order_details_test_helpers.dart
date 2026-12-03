import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/presentation/pages/mobile_order_flow_screen.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/order_entry/data/repositories/order_entry_repository.dart';

class FakeActiveBrandNotifier extends ActiveBrandNotifier {
  FakeActiveBrandNotifier(this._brand);
  final AssignedBrand _brand;
  @override
  AssignedBrand build() => _brand;
}

class MockOrderEntryRepository implements OrderEntryRepository {
  MockOrderEntryRepository({
    this.shouldFailCreate = false,
    this.createErrorMessage = 'Item stockout during draft creation',
  });

  final bool shouldFailCreate;
  final String createErrorMessage;

  int createCallCount = 0;
  int confirmCallCount = 0;
  Map<String, dynamic>? lastCreatePayload;
  Map<String, dynamic>? lastConfirmPayload;

  @override
  Future<Map<String, dynamic>> createOrder({
    required MenuChannel channel,
    required List<CartLine> lines,
    String? reference,
    String? merchantStoreReference,
    String? notes,
  }) async {
    createCallCount++;
    lastCreatePayload = {
      'channel': channel,
      'reference': reference,
      'linesCount': lines.length,
      'menuItemIds': lines.map((line) => line.item.id).toList(),
    };

    if (shouldFailCreate) {
      throw DioException(
        requestOptions: RequestOptions(path: '/orders'),
        response: Response(
          requestOptions: RequestOptions(path: '/orders'),
          statusCode: 400,
          data: {'message': createErrorMessage},
        ),
      );
    }

    return {
      'order_id': '42424242-4242-4242-8242-424242424242',
      'order_code': 'GC-00042',
      'order_number': 42,
      'brand_id': '44444444-4444-4444-8444-444444444444',
      'order_channel': channel.apiValue,
      'table_reference': reference,
      'status': 'DRAFT',
      'payment_status': 'UNPAID',
    };
  }

  @override
  Future<Map<String, dynamic>> getOrder(String orderId) async {
    return {
      'order_id': orderId,
      'order_code': 'GC-00042',
      'order_number': 42,
      'brand_id': '44444444-4444-4444-8444-444444444444',
      'status': 'CONFIRMED',
      'payment_status': 'UNPAID',
      'kitchen_tickets_order': {'ticket_number': 'T-042', 'status': 'QUEUED'},
    };
  }

  @override
  Future<Map<String, dynamic>> voidDraftOrder({required String orderId}) async {
    return {'order_id': orderId, 'status': 'VOIDED'};
  }

  @override
  Future<Map<String, dynamic>> confirmOrder({
    required String orderId,
    String? paymentMethod,
    String? paymentStatus,
    String? paymentReference,
  }) async {
    confirmCallCount++;
    lastConfirmPayload = {
      'orderId': orderId,
      'paymentMethod': paymentMethod,
      'paymentStatus': paymentStatus,
    };

    return {
      'order_id': orderId,
      'order_code': 'GC-00042',
      'order_number': 42,
      'brand_id': '44444444-4444-4444-8444-444444444444',
      'status': 'CONFIRMED',
      'payment_status': paymentStatus ?? 'UNPAID',
      'kitchen_tickets_order': {'ticket_number': 'T-042', 'status': 'QUEUED'},
    };
  }

  @override
  Future<Map<String, dynamic>> cancelDraftOrder({
    required String orderId,
    String? cancellationReason,
  }) async {
    return {'order_id': orderId, 'status': 'CANCELLED'};
  }
}

final sampleBrand = AssignedBrand(
  id: '44444444-4444-4444-8444-444444444444',
  code: 'GC',
  name: 'Gamcheon',
);

final sampleItem = MenuItem(
  id: '22222222-2222-4222-8222-222222222222',
  name: 'Gamcheon Samgyupsal Rice Bowl',
  description: 'Pork belly over rice',
  pricesCentavos: const {MenuChannel.dineIn: 26000},
);

Widget createSubject(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: MobileOrderFlowScreen(initialStep: 3)),
  );
}
