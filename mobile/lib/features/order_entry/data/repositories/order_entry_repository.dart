import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';

/// Generates an RFC 4122 v4 UUID.
String generateOrderId([Random? random]) {
  final rng = random ?? _secureOrFallbackRandom();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10xx

  String hex(int byte) => byte.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).join();
  return '${h.substring(0, 8)}-'
      '${h.substring(8, 12)}-'
      '${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-'
      '${h.substring(20, 32)}';
}

Random _secureOrFallbackRandom() {
  try {
    return Random.secure();
  } catch (_) {
    return Random();
  }
}

/// Serializes the order channel, references, and cart lines for draft creation.
Map<String, dynamic> buildCreateOrderPayload({
  required MenuChannel channel,
  required List<CartLine> lines,
  String? reference,
  String? merchantStoreReference,
  String? notes,
}) {
  final trimmedReference = reference?.trim() ?? '';
  final trimmedStore = merchantStoreReference?.trim() ?? '';
  final trimmedNotes = notes?.trim() ?? '';

  return <String, dynamic>{
    'order_channel': channel.apiValue,
    if (channel == MenuChannel.dineIn && trimmedReference.isNotEmpty)
      'table_reference': trimmedReference,
    if (channel.isPlatform && trimmedStore.isNotEmpty)
      'merchant_store_reference': trimmedStore,
    if (channel.isPlatform && trimmedReference.isNotEmpty)
      'external_order_reference': trimmedReference,
    if (channel == MenuChannel.takeaway &&
        (trimmedReference.isNotEmpty || trimmedNotes.isNotEmpty))
      'notes': trimmedReference.isEmpty
          ? trimmedNotes
          : (trimmedNotes.isEmpty
                ? trimmedReference
                : '$trimmedReference · $trimmedNotes'),
    if (channel != MenuChannel.takeaway && trimmedNotes.isNotEmpty)
      'notes': trimmedNotes,
    'lines': [
      for (final line in lines)
        {
          'menu_item_id': line.item.id,
          'quantity': line.quantity,
          if (line.selectedModifierIds.isNotEmpty)
            'modifier_ids': line.selectedModifierIds,
          if (line.kitchenNote != null && line.kitchenNote!.trim().isNotEmpty)
            'notes': line.kitchenNote!.trim(),
        },
    ],
  };
}

class OrderEntryRepository {
  OrderEntryRepository(this._dio);

  final Dio _dio;

  /// Sends a new order to `POST /orders`.
  Future<Map<String, dynamic>> createOrder({
    required MenuChannel channel,
    required List<CartLine> lines,
    String? reference,
    String? merchantStoreReference,
    String? notes,
  }) async {
    final payload = buildCreateOrderPayload(
      channel: channel,
      lines: lines,
      reference: reference,
      merchantStoreReference: merchantStoreReference,
      notes: notes,
    );

    final response = await _dio.post<Map<String, dynamic>>(
      '/orders',
      data: payload,
    );
    final body = response.data;
    if (body == null) {
      throw const FormatException('Invalid create order response.');
    }
    return body;
  }

  /// Fetches an existing order by its ID at `GET /orders/:orderId`.
  Future<Map<String, dynamic>> getOrder(String orderId) async {
    final response = await _dio.get<Map<String, dynamic>>('/orders/$orderId');
    final body = response.data;
    if (body == null) {
      throw const FormatException('Invalid get order response.');
    }
    return body;
  }

  /// Confirms an existing draft order at `POST /orders/:orderId/confirm`.
  ///
  /// On repeat confirmation, the server returns 409 ORDER_NOT_CONFIRMABLE
  /// without returning the order. In this case, we refetch via `GET /orders/:id`.
  Future<Map<String, dynamic>> confirmOrder({
    required String orderId,
    String? paymentMethod,
    String? paymentStatus,
    String? paymentReference,
  }) async {
    final payload = <String, dynamic>{};
    if (paymentMethod != null) payload['payment_method'] = paymentMethod;
    if (paymentStatus != null) payload['payment_status'] = paymentStatus;
    if (paymentReference != null) {
      payload['payment_reference'] = paymentReference;
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/orders/$orderId/confirm',
        data: payload.isEmpty ? null : payload,
      );
      final body = response.data;
      if (body == null) {
        throw const FormatException('Invalid confirm order response.');
      }
      return body;
    } on DioException catch (e) {
      final data = e.response?.data;
      final code = data is Map ? data['code'] : null;
      if (e.response?.statusCode == 409 && code == 'ORDER_NOT_CONFIRMABLE') {
        return getOrder(orderId);
      }
      rethrow;
    }
  }

  /// Cancels an unconfirmed draft order at `POST /orders/:orderId/cancel`.
  ///
  /// The body [cancellationReason] is optional for drafts.
  Future<Map<String, dynamic>> cancelDraftOrder({
    required String orderId,
    String? cancellationReason,
  }) async {
    final payload = <String, dynamic>{
      if (cancellationReason != null && cancellationReason.trim().isNotEmpty)
        'cancellation_reason': cancellationReason.trim(),
    };
    final response = await _dio.post<Map<String, dynamic>>(
      '/orders/$orderId/cancel',
      data: payload,
    );
    final body = response.data;
    if (body == null) {
      throw const FormatException('Invalid cancel draft order response.');
    }
    return body;
  }

  /// Voids an unpaid draft order at `POST /orders/:orderId/void`.
  ///
  /// No reason is required. If the order is already voided (409
  /// `ORDER_ALREADY_VOIDED`), returns the existing order via `GET /orders/:id`.
  Future<Map<String, dynamic>> voidDraftOrder({required String orderId}) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/orders/$orderId/void',
      );
      final body = response.data;
      if (body == null) {
        throw const FormatException('Invalid void order response.');
      }
      return body;
    } on DioException catch (e) {
      final data = e.response?.data;
      final code = data is Map ? data['code'] : null;
      if (e.response?.statusCode == 409 && code == 'ORDER_ALREADY_VOIDED') {
        return getOrder(orderId);
      }
      rethrow;
    }
  }
}

final orderEntryRepositoryProvider = Provider<OrderEntryRepository>(
  (ref) => OrderEntryRepository(ref.watch(dioProvider)),
);
