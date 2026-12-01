import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/api/api_client.dart';

final checkoutRepositoryProvider = Provider<CheckoutRepository>((ref) {
  final dio = ref.watch(dioProvider);
  return CheckoutRepository(dio);
});

class CheckoutException implements Exception {
  const CheckoutException(this.message, {this.code, this.statusCode});

  final String message;
  final String? code;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Repository for completing payments via `POST /orders/:orderId/payment`.
class CheckoutRepository {
  CheckoutRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> processPayment({
    required String orderId,
    required String paymentMethod,
    required double amountTendered,
    String? paymentReference,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/orders/$orderId/payment',
        data: {
          'payment_method': paymentMethod,
          'amount_tendered': amountTendered,
          if (paymentReference != null && paymentReference.trim().isNotEmpty)
            'payment_reference': paymentReference.trim(),
        },
      );

      return response.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      final data = e.response?.data;
      String? errorMessage;
      String? code;

      if (data is Map<String, dynamic>) {
        errorMessage = data['message']?.toString();
        code = data['code']?.toString();
      }

      throw CheckoutException(
        errorMessage ?? e.message ?? 'Payment failed to process',
        code: code,
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// Applies a Senior Citizen or PWD discount via `POST /orders/:orderId/discount`.
  Future<Map<String, dynamic>> applyDiscount({
    required String orderId,
    required String discountType,
    required String idNumber,
    required String holderName,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/orders/$orderId/discount',
        data: {
          'discount_type': discountType,
          'id_number': idNumber.trim(),
          'holder_name': holderName.trim(),
        },
      );

      return response.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      final data = e.response?.data;
      String? errorMessage;
      String? code;

      if (data is Map<String, dynamic>) {
        errorMessage = data['message']?.toString();
        code = data['code']?.toString();
      }

      throw CheckoutException(
        errorMessage ?? e.message ?? 'Discount could not be applied',
        code: code,
        statusCode: e.response?.statusCode,
      );
    }
  }
}
