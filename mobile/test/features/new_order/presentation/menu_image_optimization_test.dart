import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/data/repositories/brand_repository.dart';
import 'package:mobile/features/new_order/data/repositories/menu_repository.dart';
import 'package:mobile/features/new_order/presentation/pages/menu_screen.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_item_grid_card.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_item_image.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_states.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';

class _FakeBrandRepository implements BrandRepository {
  _FakeBrandRepository(this.brands);
  final List<AssignedBrand> brands;

  @override
  Future<List<AssignedBrand>> getAll({bool activeOnly = true}) async => brands;

  @override
  Future<AssignedBrand> getById(String brandId) async =>
      brands.firstWhere((b) => b.id == brandId);
}

class _CountingMenuRepository implements MenuRepository {
  final Map<String, int> callsByBrand = {};

  @override
  Future<List<MenuItem>> getByBrand(
    String brandId, {
    bool activeOnly = true,
  }) async {
    callsByBrand[brandId] = (callsByBrand[brandId] ?? 0) + 1;
    return [
      MenuItem(
        id: 'item-$brandId',
        name: 'Dish for $brandId',
        description: 'Freshly prepared',
        pricesCentavos: const {MenuChannel.dineIn: 19900},
      ),
    ];
  }
}

void main() {
  group('menuImageCacheKey', () {
    test('UT-MOB-MENU-IMG-001 preserves static and versioned URLs', () {
      expect(
        menuImageCacheKey('https://cdn.example.com/menu/burger.jpg'),
        'https://cdn.example.com/menu/burger.jpg',
      );
      expect(
        menuImageCacheKey('https://cdn.example.com/menu/burger.jpg?v=3'),
        'https://cdn.example.com/menu/burger.jpg?v=3',
      );
    });

    test('UT-MOB-MENU-IMG-002 strips expiring signed query parameters for stable caching', () {
      const signedA =
          'https://storage.example.com/bucket/dish.webp?token=abc123&expires=1700000000';
      const signedB =
          'https://storage.example.com/bucket/dish.webp?token=xyz999&expires=1700099999';

      expect(
        menuImageCacheKey(signedA),
        'https://storage.example.com/bucket/dish.webp',
      );
      expect(menuImageCacheKey(signedA), equals(menuImageCacheKey(signedB)));
    });
  });

  group('bucketMenuImageWidth', () {
    test('UT-MOB-MENU-IMG-003 quantizes physical widths into shared cache buckets', () {
      expect(bucketMenuImageWidth(180), 256);
      expect(bucketMenuImageWidth(256), 256);
      expect(bucketMenuImageWidth(310), 384);
      expect(bucketMenuImageWidth(480), 512);
      expect(bucketMenuImageWidth(900), 720);
      expect(bucketMenuImageWidth(double.infinity), 512);
    });
  });

  group('MenuCatalogView progressive rendering', () {
    testWidgets(
      'WT-MOB-MENU-IMG-001 renders menu cards immediately without blocking on network image preload',
      (tester) async {
        tester.view.physicalSize = const Size(1068, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        const networkItems = [
          MenuItem(
            id: 'net-1',
            name: 'Spicy Chicken Bowl',
            description: 'Crispy chicken with gochujang glaze',
            imageUrl: 'https://cdn.example.com/menu/spicy-chicken.jpg',
            pricesCentavos: {MenuChannel.dineIn: 24500},
          ),
          MenuItem(
            id: 'net-2',
            name: 'Garlic Butter Wings',
            description: '6-piece crispy wings',
            imageUrl: 'https://cdn.example.com/menu/wings.jpg',
            pricesCentavos: {MenuChannel.dineIn: 29500},
          ),
        ];

        final container = ProviderContainer(
          overrides: [
            menuItemsProvider.overrideWith((ref) async => networkItems),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: counterTheme,
              home: const Scaffold(body: MenuScreen()),
            ),
          ),
        );
        // Pump a single frame after provider resolves; items must render
        // immediately instead of waiting on a 6-second image preload gate.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(MenuGridSkeleton), findsNothing);
        expect(find.byType(MenuItemGridCard), findsNWidgets(2));
        expect(find.text('Spicy Chicken Bowl'), findsOneWidget);
        expect(find.text('Garlic Butter Wings'), findsOneWidget);
        expect(find.byType(MenuItemImage), findsNWidgets(2));
      },
    );
  });

  group('Per-brand menu catalog cache', () {
    const brandA = AssignedBrand(
      id: 'fdf3a147-b1bd-4985-8ff4-c4f1b7db719d',
      code: 'GC',
      name: 'Gamcheon',
    );
    const brandB = AssignedBrand(
      id: '889c31f7-56fd-43c9-84a8-a7d8959151a4',
      code: 'AI',
      name: "Aurelia's Inasal",
    );

    test(
      'UT-MOB-MENU-IMG-004 reuses cached brand catalog across brand switches and refetches on invalidation',
      () async {
        final brandRepo = _FakeBrandRepository([brandA, brandB]);
        final menuRepo = _CountingMenuRepository();

        final container = ProviderContainer(
          overrides: [
            brandRepositoryProvider.overrideWithValue(brandRepo),
            menuRepositoryProvider.overrideWithValue(menuRepo),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(menuItemsProvider, (_, _) {});
        addTearDown(sub.close);

        container.read(activeBrandProvider.notifier).select(brandA);
        final firstA = await container.read(menuItemsProvider.future);
        expect(firstA.single.id, 'item-${brandA.id}');
        expect(menuRepo.callsByBrand[brandA.id], 1);

        // Switch to brand B -> fetches brand B once.
        container.read(activeBrandProvider.notifier).select(brandB);
        final firstB = await container.read(menuItemsProvider.future);
        expect(firstB.single.id, 'item-${brandB.id}');
        expect(menuRepo.callsByBrand[brandB.id], 1);

        // Switch back to brand A -> served from cache (no second fetch).
        container.read(activeBrandProvider.notifier).select(brandA);
        final secondA = await container.read(menuItemsProvider.future);
        expect(secondA.single.id, 'item-${brandA.id}');
        expect(menuRepo.callsByBrand[brandA.id], 1);

        // Explicit invalidation triggers a fresh fetch.
        container.invalidate(brandMenuCatalogProvider);
        container.invalidate(menuItemsProvider);
        await container.read(menuItemsProvider.future);
        expect(menuRepo.callsByBrand[brandA.id], 2);
      },
    );
  });
}
