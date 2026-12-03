import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_ticket.dart';
import 'package:mobile/features/kitchen/kitchen_board/providers/kitchen_board_enricher.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/order_entry/data/repositories/order_entry_repository.dart';

void main() {
  const sampleItem = MenuItem(
    id: '11111111-1111-4111-8111-111111111111',
    name: 'Chicken Inasal',
    description: 'Grilled chicken',
    pricesCentavos: {MenuChannel.dineIn: 19900, MenuChannel.takeaway: 19900},
    category: 'Mains',
  );

  group('Order notes serialization in buildCreateOrderPayload', () {
    test('UT-MOB-KITCHEN-NOTES-001 includes trimmed per-line kitchenNote in lines payload', () {
      final payload = buildCreateOrderPayload(
        channel: MenuChannel.dineIn,
        reference: 'T-04',
        lines: const [
          CartLine(
            id: 'line-1',
            item: sampleItem,
            quantity: 2,
            kitchenNote: '  No onions, sauce on the side  ',
          ),
          CartLine(
            id: 'line-2',
            item: sampleItem,
            quantity: 1,
            kitchenNote: '   ',
          ),
        ],
      );

      final lines = payload['lines'] as List<dynamic>;
      expect(lines, hasLength(2));
      expect(
        (lines[0] as Map<String, dynamic>)['notes'],
        'No onions, sauce on the side',
      );
      expect((lines[1] as Map<String, dynamic>).containsKey('notes'), isFalse);
    });

    test('UT-MOB-KITCHEN-NOTES-002 includes order-level notes for takeaway even without reference', () {
      final payload = buildCreateOrderPayload(
        channel: MenuChannel.takeaway,
        reference: '',
        notes: 'Pack utensils separately',
        lines: const [CartLine(id: 'line-3', item: sampleItem, quantity: 1)],
      );

      expect(payload['notes'], 'Pack utensils separately');
    });
  });

  group('KitchenBoardTicket notes parsing and enrichment', () {
    test('UT-MOB-KITCHEN-NOTES-003 tryFromApiJson parses item notes and order-level notes', () {
      final ticket = KitchenBoardTicket.tryFromApiJson({
        'kitchen_ticket_id': 'kt-1',
        'order_id': 'ord-1',
        'order_code': 'AI-0001',
        'ticket_number': 'T-001',
        'status': 'QUEUED',
        'order_items': [
          {
            'order_item_id': 'oi-1',
            'menu_item_id': sampleItem.id,
            'item_name': 'Chicken Inasal',
            'quantity': 1,
            'notes': 'No chili oil',
          },
        ],
        'order': {'notes': 'Pack sauces separately'},
      });

      expect(ticket, isNotNull);
      expect(
        ticket!.data.items.first.modifiers,
        contains('Note: No chili oil'),
      );
      expect(
        ticket.data.items.first.modifiers,
        contains('Note: Pack sauces separately'),
      );
    });

    test('UT-MOB-KITCHEN-NOTES-004 applyOrder merges item and order notes without duplicating', () {
      final initial = KitchenBoardTicket.tryFromApiJson({
        'kitchen_ticket_id': 'kt-2',
        'order_id': 'ord-2',
        'order_code': 'AI-0002',
        'ticket_number': 'T-002',
        'status': 'QUEUED',
        'order_items': [
          {
            'order_item_id': 'oi-2',
            'menu_item_id': sampleItem.id,
            'item_name': 'Chicken Inasal',
            'quantity': 1,
          },
        ],
      })!;

      final orderPayload = {
        'order_channel': 'DINE_IN',
        'table_reference': 'T-09',
        'notes': 'Allergic to peanuts',
        'order_items_order': [
          {
            'order_item_id': 'oi-2',
            'menu_item_id': sampleItem.id,
            'item_name': 'Chicken Inasal',
            'quantity': 1,
            'notes': 'Less salt',
          },
        ],
      };

      final enriched = initial.applyOrder(orderPayload);
      expect(enriched.data.items.first.modifiers, [
        'Note: Less salt',
        'Note: Allergic to peanuts',
      ]);

      // Applying the same order again does not duplicate notes.
      final appliedTwice = enriched.applyOrder(orderPayload);
      expect(appliedTwice.data.items.first.modifiers, [
        'Note: Less salt',
        'Note: Allergic to peanuts',
      ]);
    });

    test('UT-MOB-KITCHEN-NOTES-005 preserveEnrichedDetails retains notes across status refresh', () {
      final previous = KitchenBoardTicket.tryFromApiJson({
        'kitchen_ticket_id': 'kt-3',
        'order_id': 'ord-3',
        'order_code': 'AI-0003',
        'ticket_number': 'T-003',
        'status': 'QUEUED',
        'order_items': [
          {
            'order_item_id': 'oi-3',
            'menu_item_id': sampleItem.id,
            'item_name': 'Chicken Inasal',
            'quantity': 1,
            'notes': 'Extra calamansi',
          },
        ],
      })!;

      // Incoming SSE/refresh update omits item notes
      final refreshed = KitchenBoardTicket.tryFromApiJson({
        'kitchen_ticket_id': 'kt-3',
        'order_id': 'ord-3',
        'order_code': 'AI-0003',
        'ticket_number': 'T-003',
        'status': 'PREPARING',
        'order_items': [
          {
            'order_item_id': 'oi-3',
            'menu_item_id': sampleItem.id,
            'item_name': 'Chicken Inasal',
            'quantity': 1,
          },
        ],
      })!;

      final preserved = KitchenBoardEnricher.preserveEnrichedDetails(
        [refreshed],
        {previous.kitchenTicketId: previous},
      );

      expect(
        preserved.single.data.items.first.modifiers,
        contains('Note: Extra calamansi'),
      );
    });
  });
}
