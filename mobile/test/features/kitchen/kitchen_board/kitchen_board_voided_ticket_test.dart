import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_ticket.dart';

void main() {
  group('KitchenBoardTicket voided ticket filtering', () {
    test(
      'UT-MOB-KITCHEN-VOID-001 returns null for tickets with VOIDED status',
      () {
        final ticket = KitchenBoardTicket.tryFromApiJson({
          'kitchen_ticket_id': '00000000-0000-4000-8000-000000000001',
          'order_id': '00000000-0000-4000-8000-000000000101',
          'order_code': 'ORD-00001',
          'ticket_number': 'T-001',
          'status': 'VOIDED',
          'created_at': '2026-12-01T10:00:00.000Z',
        });

        expect(ticket, isNull);
      },
    );

    test('UT-MOB-KITCHEN-VOID-002 returns null when embedded order status is VOIDED', () {
      final ticket = KitchenBoardTicket.tryFromApiJson({
        'kitchen_ticket_id': '00000000-0000-4000-8000-000000000002',
        'order_id': '00000000-0000-4000-8000-000000000102',
        'order_code': 'ORD-00002',
        'ticket_number': 'T-002',
        'status': 'QUEUED',
        'created_at': '2026-12-01T10:00:00.000Z',
        'order': {
          'order_id': '00000000-0000-4000-8000-000000000102',
          'status': 'VOIDED',
        },
      });

      expect(ticket, isNull);
    });

    test(
      'UT-MOB-KITCHEN-VOID-003 keeps active QUEUED tickets on the board',
      () {
        final ticket = KitchenBoardTicket.tryFromApiJson({
          'kitchen_ticket_id': '00000000-0000-4000-8000-000000000003',
          'order_id': '00000000-0000-4000-8000-000000000103',
          'order_code': 'ORD-00003',
          'ticket_number': 'T-003',
          'status': 'QUEUED',
          'created_at': '2026-12-01T10:00:00.000Z',
          'order': {
            'order_id': '00000000-0000-4000-8000-000000000103',
            'status': 'CONFIRMED',
          },
        });

        expect(ticket, isNotNull);
        expect(ticket!.data.ticketNumber, 'T-003');
      },
    );
  });
}
