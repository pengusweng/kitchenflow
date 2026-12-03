import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_card.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_detail_pane.dart';

void main() {
  group('Confirmed At Parsing & Display', () {
    final fixedConfirmedAt = DateTime(2026, 11, 30, 10, 30);

    test('UT-MOB-ORDERS-CONFIRMED-AT-001 parses confirmed_at from API JSON into confirmedAt DateTime', () {
      final json = {
        'order_id': 'ord-test-001',
        'order_code': 'GC-00101',
        'status': 'CONFIRMED',
        'order_channel': 'TAKEAWAY',
        'confirmed_at': '2026-11-30T10:30:00.000Z',
        'created_at': '2026-11-30T10:25:00.000Z',
        'order_items_order': [
          {
            'order_item_id': 'item-1',
            'item_name': 'Chicken Sandwich',
            'quantity': 1,
            'unit_price': 250.0,
          },
        ],
      };

      final order = RecentOrder.fromApiJson(json);
      expect(order.confirmedAt, isNotNull);
      expect(order.confirmedAt!.year, 2026);
      expect(order.confirmedAt!.month, 11);
      expect(order.confirmedAt!.day, 30);
      expect(order.isConfirmed, isTrue);
    });

    testWidgets(
      'WT-MOB-ORDERS-CONFIRMED-AT-001 RecentOrderDetailPane renders Confirmed at date and time',
      (tester) async {
        final order = RecentOrder(
          id: 'ord-test-001',
          orderCode: 'GC-00101',
          ticketNumber: 'T-001',
          channel: 'Takeaway',
          tableOrPickup: 'Pick Up',
          tab: RecentOrderTab.open,
          orderStatus: 'CONFIRMED',
          statusLabel: 'Confirmed',
          totalCentavos: 25000,
          confirmedAt: fixedConfirmedAt,
          createdAt: fixedConfirmedAt.subtract(const Duration(minutes: 5)),
          items: const [
            RecentOrderItem(
              id: 'item-1',
              menuItemId: 'menu-1',
              name: 'Chicken Sandwich',
              quantity: 1,
              unitPriceCentavos: 25000,
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: counterTheme,
            home: Scaffold(body: RecentOrderDetailPane(order: order)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Confirmed at'), findsOneWidget);
        expect(find.textContaining('Nov 30, 2026'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-CONFIRMED-AT-002 RecentOrderCard displays confirmed time when confirmedAt is set',
      (tester) async {
        final order = RecentOrder(
          id: 'ord-test-001',
          orderCode: 'GC-00101',
          ticketNumber: 'T-001',
          channel: 'Takeaway',
          tableOrPickup: 'Pick Up',
          tab: RecentOrderTab.open,
          orderStatus: 'CONFIRMED',
          statusLabel: 'Confirmed',
          totalCentavos: 25000,
          confirmedAt: fixedConfirmedAt,
          createdAt: fixedConfirmedAt.subtract(const Duration(minutes: 5)),
          items: const [],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: counterTheme,
            home: Scaffold(
              body: RecentOrderCard(
                order: order,
                isSelected: false,
                onTap: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Confirmed ·'), findsOneWidget);
      },
    );

    test('UT-MOB-ORDERS-CONFIRMED-AT-002 parses latest action timestamp across order and kitchen ticket fields', () {
      final json = {
        'order_id': 'ord-test-002',
        'order_code': 'GC-00102',
        'status': 'PREPARING',
        'order_channel': 'DINE_IN',
        'confirmed_at': '2026-11-30T10:30:00.000Z',
        'created_at': '2026-11-30T10:25:00.000Z',
        'modified_at': '2026-11-30T10:35:00.000Z',
        'kitchen_tickets_order': {
          'kitchen_ticket_id': 'kt-1',
          'ticket_number': 'T-002',
          'status': 'READY',
          'acknowledged_at': '2026-11-30T10:32:00.000Z',
          'preparation_started_at': '2026-11-30T10:35:00.000Z',
          'ready_at': '2026-11-30T10:42:00.000Z',
          'modified_at': '2026-11-30T10:42:00.000Z',
        },
        'order_items_order': <Object>[],
      };

      final order = RecentOrder.fromApiJson(json);
      expect(order.lastActionAt, DateTime.parse('2026-11-30T10:42:00.000Z'));
      expect(
        order.effectiveLastActionAt,
        DateTime.parse('2026-11-30T10:42:00.000Z'),
      );
      expect(order.lastActionPrefix, 'Ready at');
    });

    testWidgets(
      'WT-MOB-ORDERS-CONFIRMED-AT-003 displays last action time and contextual prefix instead of confirmed time',
      (tester) async {
        final confirmedAt = DateTime(2026, 11, 30, 10, 30);
        final voidedAt = DateTime(2026, 11, 30, 11, 15);
        final order = RecentOrder(
          id: 'ord-test-003',
          orderCode: 'GC-00103',
          ticketNumber: 'T-003',
          channel: 'Takeaway',
          tableOrPickup: 'Pick Up',
          tab: RecentOrderTab.closed,
          orderStatus: 'VOIDED',
          ticketStatus: 'VOIDED',
          statusLabel: 'Voided',
          totalCentavos: 25000,
          confirmedAt: confirmedAt,
          lastActionAt: voidedAt,
          createdAt: confirmedAt.subtract(const Duration(minutes: 5)),
          items: const [],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: counterTheme,
            home: Scaffold(
              body: Column(
                children: [
                  RecentOrderCard(
                    order: order,
                    isSelected: false,
                    onTap: () {},
                  ),
                  Expanded(child: RecentOrderDetailPane(order: order)),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Voided · 11:15 AM'), findsOneWidget);
        expect(
          find.textContaining('Voided at Nov 30, 2026 · 11:15 AM'),
          findsOneWidget,
        );
      },
    );
  });
}
