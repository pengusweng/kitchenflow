import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/repositories/kitchen_handover_api.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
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

void main() {
  group('Kitchen Board Cancellation Permissions', () {
    test('UT-MOB-KITCHEN-CANCEL-001 KITCHEN_HEAD and KITCHEN_STAFF cannot cancel tickets', () {
      expect(UserRole.kitchenHead.canCancelTicket, isFalse);
      expect(UserRole.kitchenStaff.canCancelTicket, isFalse);
      expect(UserRole.cashierStaff.canCancelTicket, isFalse);
      expect(UserRole.manager.canCancelTicket, isFalse);
    });

    test('UT-MOB-KITCHEN-CANCEL-002 SUPERVISOR and SUPERADMIN are authorized to cancel tickets', () {
      expect(UserRole.supervisor.canCancelTicket, isTrue);
      expect(UserRole.superadmin.canCancelTicket, isTrue);
    });
  });

  group('KitchenHandoverApi Endpoints', () {
    test('UT-MOB-KITCHEN-CANCEL-003 cancelTicket posts to /orders/:orderId/cancel with cancellation_reason', () async {
      const orderId = '00000000-0000-4000-8000-000000000088';
      final adapter = _RecordingAdapter(
        (_) async => _json({'status': 'CANCELLED'}),
      );
      final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl))
        ..httpClientAdapter = adapter;

      final api = KitchenHandoverApi(
        dio: dio,
        endpoint: (path) => '${AppConfig.apiBaseUrl}$path',
        errorMessage: (e) => e.message ?? 'error',
        onAcknowledge: (_, {preparerId}) async {},
        onPrepare: (_, {preparerId}) async {},
        onSendToQc: (_, {preparerId}) async {},
        onPassQc: ({attemptId, checkerId, required kitchenTicketId}) async {},
      );

      await api.cancelTicket(
        orderId: orderId,
        reason: 'Customer cancelled at kitchen counter',
      );

      expect(adapter.requests, hasLength(1));
      final request = adapter.requests.first;
      expect(request.method, 'POST');
      expect(
        request.uri.toString(),
        'http://localhost:3000/api/orders/$orderId/cancel',
      );
      expect(request.data, {
        'cancellation_reason': 'Customer cancelled at kitchen counter',
      });
    });

    test('UT-MOB-KITCHEN-CANCEL-004 fetchOrder sends GET /orders/:orderId without brandId', () async {
      const orderId = '00000000-0000-4000-8000-000000000088';
      final adapter = _RecordingAdapter(
        (_) async => _json({
          'order_id': orderId,
          'order_channel': 'TAKEAWAY',
          'status': 'CONFIRMED',
        }),
      );
      final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl))
        ..httpClientAdapter = adapter;

      final api = KitchenHandoverApi(
        dio: dio,
        endpoint: (path) => '${AppConfig.apiBaseUrl}$path',
        errorMessage: (e) => e.message ?? 'error',
        onAcknowledge: (_, {preparerId}) async {},
        onPrepare: (_, {preparerId}) async {},
        onSendToQc: (_, {preparerId}) async {},
        onPassQc: ({attemptId, checkerId, required kitchenTicketId}) async {},
      );

      final order = await api.fetchOrder(orderId: orderId);

      expect(adapter.requests, hasLength(1));
      final request = adapter.requests.first;
      expect(request.method, 'GET');
      expect(
        request.uri.toString(),
        'http://localhost:3000/api/orders/$orderId',
      );
      expect(order, isNotNull);
      expect(order!['order_channel'], 'TAKEAWAY');
    });
  });
}
