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
            home: Scaffold(
              body: RecentOrderDetailPane(order: order),
            ),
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
  });
}
