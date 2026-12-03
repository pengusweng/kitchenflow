import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/features/orders/cancel/data/models/cancel_order_outcome.dart';

/// Sends cancellation requests to `POST /orders/:orderId/cancel`.
///
/// Only SUPERVISOR and SUPERADMIN roles are authorized to cancel orders.
/// The endpoint requires a `cancellation_reason` once the order has a kitchen ticket
/// (returns 400 CANCELLATION_REASON_REQUIRED if missing).
/// The server returns the updated order with `kitchen_tickets_order` inside it.
class CancelOrderRepository {
  CancelOrderRepository(this._dio);

  final Dio _dio;

  Future<CancelOrderResult> cancel({
    required String orderId,
    String? reason,
  }) async {
    try {
      final trimmedReason = reason?.trim();
      final response = await _dio.post<Map<String, dynamic>>(
        '/orders/$orderId/cancel',
        data: {
          if (trimmedReason != null && trimmedReason.isNotEmpty)
            'cancellation_reason': trimmedReason,
        },
      );

      final body = response.data;
      if (body == null) {
        return const CancelOrderDenied(
          'The server returned an empty cancellation response.',
          retryable: true,
        );
      }

      // Response is now just the order, with kitchen_tickets_order inside it.
      // Parse it as an order, not { order, ticket }.
      final orderData = (body['order'] is Map<String, dynamic>)
          ? body['order'] as Map<String, dynamic>
          : body;

      return CancelOrderAccepted(CancelOrderOutcome.fromJson(orderData));
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode;
      return CancelOrderDenied(
        _message(error),
        statusCode: statusCode,
        // No response, or a server-side failure: the cancellation may or may
        // not have committed, so retrying with the same reason is safe.
        retryable: statusCode == null || statusCode >= 500,
      );
    } on FormatException catch (error) {
      return CancelOrderDenied(error.message, retryable: true);
    }
  }

  String _message(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode == 403) {
      return 'Only supervisors and superadmins may cancel orders.';
    }

    final data = error.response?.data;
    if (data is Map) {
      final code = data['code'];
      final message = data['message'];
      if (code == 'CANCELLATION_REASON_REQUIRED' ||
          message == 'CANCELLATION_REASON_REQUIRED' ||
          (message is String &&
              message.contains('CANCELLATION_REASON_REQUIRED'))) {
        return 'A cancellation reason is required once the order has a kitchen ticket.';
      }
      if (code == 'ORDER_ALREADY_CANCELLED' ||
          message == 'ORDER_ALREADY_CANCELLED' ||
          (message is String && message.contains('ORDER_ALREADY_CANCELLED'))) {
        return 'Order is already cancelled.';
      }
      if (code == 'ORDER_ALREADY_COMPLETED' ||
          message == 'ORDER_ALREADY_COMPLETED' ||
          (message is String && message.contains('ORDER_ALREADY_COMPLETED'))) {
        return 'Cannot cancel order. Order is already completed.';
      }
      if (code == 'KITCHEN_TICKET_INVALID_STATUS' ||
          message == 'KITCHEN_TICKET_INVALID_STATUS' ||
          (message is String &&
              message.contains('KITCHEN_TICKET_INVALID_STATUS'))) {
        return 'Cannot cancel ticket. Ticket has already been handed over.';
      }
      if (message is String && message.trim().isNotEmpty) return message;
      if (message is List && message.isNotEmpty) {
        return message.first.toString();
      }
    }

    if (error.response == null) {
      return 'Could not reach the server. Recheck the order status before '
          'trying again.';
    }

    return switch (statusCode) {
      400 => 'A cancellation reason is required once the order has a kitchen ticket.',
      401 => 'Your session expired. Sign in again.',
      403 => 'Only supervisors and superadmins may cancel orders.',
      404 => 'Order not found.',
      409 => 'Completed orders or handed-over tickets cannot be cancelled.',
      _ => 'The server rejected the cancellation.',
    };
  }
}

final cancelOrderRepositoryProvider = Provider<CancelOrderRepository>(
  (ref) => CancelOrderRepository(ref.watch(dioProvider)),
);
