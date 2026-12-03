import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

const _orderId = '11111111-2222-4333-8444-555555555555';
const _paymentPath = '/orders/$_orderId/payment';
const _discountPath = '/orders/$_orderId/discount';

class _PaymentAdapter implements HttpClientAdapter {
  _PaymentAdapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int status, Map<String, Object> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ProviderContainer _checkoutContainer(_PaymentAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://example.test/api'))
    ..httpClientAdapter = adapter;
  final container = ProviderContainer(
    overrides: [dioProvider.overrideWithValue(dio)],
  );
  addTearDown(() {
    container.dispose();
    dio.close(force: true);
  });
  return container;
}

void main() {
  final checkout = checkoutProvider(
    RecentOrder(
      id: _orderId,
      orderCode: 'ORD-00042',
      ticketNumber: '#42',
      channel: 'Takeaway',
      tableOrPickup: 'Pick Up',
      tab: RecentOrderTab.forPayment,
      orderStatus: 'PREPARING',
      statusLabel: 'Preparing',
      paymentStatus: 'UNPAID',
      createdAt: DateTime.utc(2026, 12, 1),
      subtotalCentavos: 25000,
      totalCentavos: 25000,
      items: const [],
    ),
  );

  test(
    'UT-MOB-CHECKOUT-007 submits cash once and shows change from the tender',
    () async {
      final requestStarted = Completer<void>();
      final response = Completer<ResponseBody>();
      final adapter = _PaymentAdapter((_) {
        if (!requestStarted.isCompleted) requestStarted.complete();
        return response.future;
      });
      final container = _checkoutContainer(adapter);
      final notifier = container.read(checkout.notifier);
      notifier.setPresetAmount(300);

      final payment = notifier.processPayment();
      late Future<bool> duplicate;
      try {
        await requestStarted.future.timeout(const Duration(seconds: 5));
        expect(container.read(checkout).isProcessing, isTrue);
        final request = adapter.requests.single;
        expect(request.method, 'POST');
        expect(request.path, _paymentPath);
        expect(request.data, {
          'payment_method': 'CASH',
          'amount_tendered': 300.0,
        });
        duplicate = notifier.processPayment();
      } finally {
        response.complete(
          _jsonResponse(201, {'amount': '250', 'amount_tendered': '300'}),
        );
      }

      expect(await payment, isTrue);
      expect(await duplicate, isFalse);
      final state = container.read(checkout);
      expect(state.isProcessing, isFalse);
      expect(state.isSuccessful, isTrue);
      expect(state.changeCentavos, 5000);
      expect(await notifier.processPayment(), isFalse);
      expect(adapter.requests, hasLength(1));
    },
  );

  test(
    'UT-MOB-CHECKOUT-008 retries card payment at the saved discounted total',
    () async {
      var paymentAttempts = 0;
      final adapter = _PaymentAdapter((request) {
        if (request.path == _discountPath) {
          return _jsonResponse(201, {
            'vat_exempt_amount': '26.79',
            'discount_amount': '44.63',
            'total': '178.58',
          });
        }
        paymentAttempts++;
        return paymentAttempts == 1
            ? _jsonResponse(503, {'message': 'Payment temporarily unavailable'})
            : _jsonResponse(201, {'amount': '178.58'});
      });
      final container = _checkoutContainer(adapter);
      final notifier = container.read(checkout.notifier);
      expect(
        await notifier.applyDiscount(
          discountType: CheckoutDiscountType.seniorCitizen,
          idNumber: 'OSCA-2026-001234',
          holderName: 'Juan Dela Cruz',
        ),
        isNull,
      );
      expect(container.read(checkout).order.totalCentavos, 17857);
      notifier.setPaymentMethod('CARD');
      notifier.setPaymentReference('  CARD-AUTH-123  ');

      expect(await notifier.processPayment(), isFalse);
      final failed = container.read(checkout);
      expect(failed.isProcessing, isFalse);
      expect(failed.isSuccessful, isFalse);
      expect(failed.isDiscountPersisted, isTrue);
      expect(failed.order.totalCentavos, 17858);
      expect(failed.errorMessage, 'Payment temporarily unavailable');
      expect(failed.canSubmit, isTrue);

      expect(await notifier.processPayment(), isTrue);
      expect(container.read(checkout).errorMessage, isNull);
      expect(container.read(checkout).isSuccessful, isTrue);
      expect(
        adapter.requests.map((request) => (request.method, request.path)),
        [
          ('POST', _discountPath),
          ('POST', _paymentPath),
          ('POST', _paymentPath),
        ],
      );
      for (final request in adapter.requests.skip(1)) {
        expect(request.data, {
          'payment_method': 'CARD',
          'amount_tendered': 178.58,
          'payment_reference': 'CARD-AUTH-123',
        });
      }
    },
  );
}
