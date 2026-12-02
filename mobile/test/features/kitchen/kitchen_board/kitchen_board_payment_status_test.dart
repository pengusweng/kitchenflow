import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_ticket.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/repositories/kitchen_board_repository.dart';
import 'package:mobile/features/kitchen/kitchen_board/providers/kitchen_board_enricher.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Object body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  group('KitchenBoardTicket payment status resolution', () {
    test(
      'UT-MOB-KDS-PAY-001 defaults Dine-in and Takeaway to Unpaid when ticket omits payment_status, and platform delivery to Paid',
      () {
        final dineIn = KitchenBoardTicket.tryFromApiJson({
          'kitchen_ticket_id': 't-1',
          'order_id': '11111111-1111-4111-8111-111111111111',
          'order_code': 'GC-0001',
          'ticket_number': 'T-001',
          'status': 'QUEUED',
          'order_channel': 'DINE_IN',
          'table_reference': '4',
        });
        expect(dineIn, isNotNull);
        expect(dineIn!.data.paymentStatus, 'Unpaid');
        expect(dineIn.hasExplicitPaymentStatus, isFalse);

        final grab = KitchenBoardTicket.tryFromApiJson({
          'kitchen_ticket_id': 't-2',
          'order_id': '22222222-2222-4222-8222-222222222222',
          'order_code': 'GC-0002',
          'ticket_number': 'T-002',
          'status': 'QUEUED',
          'order_channel': 'GRABFOOD',
          'external_order_reference': 'GF-123',
        });
        expect(grab, isNotNull);
        expect(grab!.data.paymentStatus, 'Paid');
        expect(grab.hasExplicitPaymentStatus, isFalse);
      },
    );

    test(
      'UT-MOB-KDS-PAY-002 KitchenBoardEnricher fetches live order payment_status even for Dine-in tickets with table reference',
      () async {
        const orderId = '11111111-1111-4111-8111-111111111111';
        var paymentStatusFromApi = 'UNPAID';

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api'))
          ..httpClientAdapter = _StubAdapter((options) {
            if (options.path == '/orders/$orderId') {
              return _jsonResponse(200, {
                'data': {
                  'order_id': orderId,
                  'order_code': 'GC-0001',
                  'order_channel': 'DINE_IN',
                  'table_reference': '4',
                  'payment_status': paymentStatusFromApi,
                },
              });
            }
            return _jsonResponse(404, {'message': 'Not found'});
          });
        final repo = KitchenBoardRepository(dio);

        final rawTicket = KitchenBoardTicket.tryFromApiJson({
          'kitchen_ticket_id': 't-1',
          'order_id': orderId,
          'order_code': 'GC-0001',
          'ticket_number': 'T-001',
          'status': 'PREPARING',
          'order_channel': 'DINE_IN',
          'table_reference': '4',
        })!;

        // 1. Initially UNPAID from backend order API
        final firstPass = await KitchenBoardEnricher.enrichTicketsWithOrders(
          repo: repo,
          tickets: [rawTicket],
          prevMap: const {},
          isMounted: () => true,
          getBrands: () async => const [],
        );
        expect(firstPass.single.data.paymentStatus, 'Unpaid');
        expect(firstPass.single.hasExplicitPaymentStatus, isTrue);

        // 2. After checkout updates order to PAID, enricher reflects Paid live
        paymentStatusFromApi = 'PAID';
        final secondPass = await KitchenBoardEnricher.enrichTicketsWithOrders(
          repo: repo,
          tickets: [rawTicket],
          prevMap: {firstPass.single.kitchenTicketId: firstPass.single},
          isMounted: () => true,
          getBrands: () async => const [],
        );
        expect(secondPass.single.data.paymentStatus, 'Paid');
        expect(secondPass.single.hasExplicitPaymentStatus, isTrue);
      },
    );
  });
}
