import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/data/models/recent_order_item.dart';
import 'package:mobile/features/orders/presentation/widgets/recent_order_items_list.dart';
import 'package:mobile/features/orders/providers/menu_item_brand_lookup_provider.dart';

void main() {
  group('RecentOrderItemsList brand grouping', () {
    const gamcheon = AssignedBrand(
      id: 'brand-gc',
      code: 'GC',
      name: 'Gamcheon',
    );
    const aurelias = AssignedBrand(
      id: 'brand-ai',
      code: 'AI',
      name: "Aurelia's Inasal",
    );
    const kingKungs = AssignedBrand(
      id: 'brand-kk',
      code: 'KK',
      name: 'King Kungs Kafé',
    );

    testWidgets(
      'WT-MOB-ORDERS-BRAND-001 groups multi-brand items by menuItemId in preferred brand order with subtotals',
      (tester) async {
        const lookup = MenuItemBrandLookup(
          byMenuItemId: {
            'mi-gc-1': gamcheon,
            'mi-ai-1': aurelias,
            'mi-kk-1': kingKungs,
          },
        );

        const items = [
          RecentOrderItem(
            id: '1',
            menuItemId: 'mi-kk-1',
            name: 'Iced Spanish Latte',
            quantity: 2,
            unitPriceCentavos: 15000,
          ),
          RecentOrderItem(
            id: '2',
            menuItemId: 'mi-gc-1',
            name: 'Korean Fried Chicken',
            quantity: 1,
            unitPriceCentavos: 28000,
          ),
          RecentOrderItem(
            id: '3',
            menuItemId: 'mi-ai-1',
            name: 'Chicken Inasal Pecho',
            quantity: 1,
            unitPriceCentavos: 19500,
          ),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RecentOrderItemsList(
                  items: items,
                  brandLookup: lookup,
                ),
              ),
            ),
          ),
        );

        final gcFinder = find.byKey(
          const ValueKey('recent-order-brand-group-GC'),
        );
        final aiFinder = find.byKey(
          const ValueKey('recent-order-brand-group-AI'),
        );
        final kkFinder = find.byKey(
          const ValueKey('recent-order-brand-group-KK'),
        );

        expect(gcFinder, findsOneWidget);
        expect(aiFinder, findsOneWidget);
        expect(kkFinder, findsOneWidget);

        // Preferred brand order: GC -> AI -> KK
        expect(
          tester.getTopLeft(gcFinder).dy,
          lessThan(tester.getTopLeft(aiFinder).dy),
        );
        expect(
          tester.getTopLeft(aiFinder).dy,
          lessThan(tester.getTopLeft(kkFinder).dy),
        );

        expect(find.text('Gamcheon'), findsOneWidget);
        expect(find.text("Aurelia's Inasal"), findsOneWidget);
        expect(find.text('King Kungs Kafé'), findsOneWidget);
        expect(
          find.text('2 items · ${formatPeso(30000)}'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-BRAND-002 places unresolved items in Other Items when at least one brand is resolved',
      (tester) async {
        const lookup = MenuItemBrandLookup(
          byMenuItemId: {'mi-gc-1': gamcheon},
        );

        const items = [
          RecentOrderItem(
            id: '1',
            menuItemId: 'mi-gc-1',
            name: 'Tteokbokki',
            quantity: 1,
            unitPriceCentavos: 18000,
          ),
          RecentOrderItem(
            id: '2',
            menuItemId: 'archived-item',
            name: 'Legacy Special',
            quantity: 1,
            unitPriceCentavos: 12000,
          ),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RecentOrderItemsList(
                  items: items,
                  brandLookup: lookup,
                ),
              ),
            ),
          ),
        );

        expect(find.text('Gamcheon'), findsOneWidget);
        expect(find.text('Other Items'), findsOneWidget);
        expect(find.text('Legacy Special'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-ORDERS-BRAND-003 renders flat list without brand header when no brand metadata is available',
      (tester) async {
        const items = [
          RecentOrderItem(
            id: '1',
            name: 'Plain Item',
            quantity: 1,
            unitPriceCentavos: 10000,
          ),
        ];

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: RecentOrderItemsList(items: items),
            ),
          ),
        );

        expect(find.text('Plain Item'), findsOneWidget);
        expect(find.text('Other Items'), findsNothing);
      },
    );

    test('UT-MOB-ORDERS-BRAND-001 RecentOrderItem.fromApiJson parses nested menu_item.brand metadata', () {
      final item = RecentOrderItem.fromApiJson({
        'order_item_id': 'oi-1',
        'menu_item_id': 'mi-1',
        'item_name': 'Kimbap',
        'quantity': 2,
        'unit_price': 150,
        'menu_item': {
          'brand': {
            'brand_id': 'b-1',
            'code': 'GC',
            'name': 'Gamcheon',
          },
        },
      });

      expect(item.brandId, 'b-1');
      expect(item.brandCode, 'GC');
      expect(item.brandName, 'Gamcheon');
    });
  });
}
