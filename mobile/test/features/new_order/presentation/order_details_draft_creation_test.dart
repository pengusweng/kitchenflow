import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/new_order/providers/order_draft_provider.dart';
import 'package:mobile/features/order_entry/data/repositories/order_entry_repository.dart';

import 'order_details_test_helpers.dart';

void main() {

  testWidgets(
    'WT-MOB-ORDER-FLOW-003 Editing after review uses a new ID; unchanged review reuses its ID',
    (tester) async {
      final repo = MockOrderEntryRepository();
      final container = ProviderContainer(
        overrides: [
          orderEntryRepositoryProvider.overrideWithValue(repo),
          assignedBrandsProvider.overrideWithValue([sampleBrand]),
        ],
      );
      addTearDown(container.dispose);
      container.read(cartProvider.notifier).add(sampleItem);
      await tester.pumpWidget(createSubject(container));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Table 1');
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();
      expect(repo.lastCreatePayload!['reference'], 'Table 1');

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();
      expect(repo.lastCreatePayload!['reference'], 'Table 1');

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Table 2');
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();
      expect(repo.createCallCount, 3);
      expect(repo.lastCreatePayload!['reference'], 'Table 2');
      expect(
        container.read(activeOrderDraftProvider)!.tableReference,
        'Table 2',
      );
    },
  );

  testWidgets(
    'WT-MOB-ORDER-FLOW-004 A failed request retries draft creation',
    (tester) async {
      final repo = MockOrderEntryRepository(shouldFailCreate: true);
      final container = ProviderContainer(
        overrides: [
          orderEntryRepositoryProvider.overrideWithValue(repo),
          assignedBrandsProvider.overrideWithValue([sampleBrand]),
        ],
      );
      addTearDown(container.dispose);
      container.read(cartProvider.notifier).add(sampleItem);
      await tester.pumpWidget(createSubject(container));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Table 1');
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();
      expect(repo.createCallCount, 2);
      expect(repo.lastCreatePayload!['reference'], 'Table 1');
    },
  );

  testWidgets(
    'WT-MOB-ORDER-FLOW-005 Step 3 submits multiple providers in one draft',
    (tester) async {
      final mockRepo = MockOrderEntryRepository();
      final container = ProviderContainer(
        overrides: [
          orderEntryRepositoryProvider.overrideWithValue(mockRepo),
          assignedBrandsProvider.overrideWithValue([sampleBrand]),
        ],
      );
      addTearDown(container.dispose);
      container.read(activeBrandProvider.notifier).select(sampleBrand);
      container.read(cartProvider.notifier).add(sampleItem);
      container
          .read(activeBrandProvider.notifier)
          .select(
            const AssignedBrand(
              id: '55555555-5555-4555-8555-555555555555',
              code: 'KK',
              name: 'King Kungs Cafe',
            ),
          );
      final otherItem = MenuItem(
        id: '66666666-6666-4666-8666-666666666666',
        name: 'Cafe meal',
        description: 'Another provider item',
        pricesCentavos: const {MenuChannel.takeaway: 15000},
      );
      container.read(cartProvider.notifier).add(otherItem);
      container.read(menuChannelProvider.notifier).select(MenuChannel.takeaway);

      await tester.pumpWidget(createSubject(container));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();

      expect(mockRepo.createCallCount, 1);
      expect(mockRepo.lastCreatePayload!['linesCount'], 2);
      expect(mockRepo.lastCreatePayload!['menuItemIds'], [
        sampleItem.id,
        otherItem.id,
      ]);
      expect(container.read(activeOrderDraftProvider), isNotNull);
      expect(container.read(cartProvider), hasLength(2));
    },
  );

  testWidgets(
    'WT-MOB-ORDER-FLOW-006 Step 3 requires table for Dine-in and does not call API when blank',
    (tester) async {
      final mockRepo = MockOrderEntryRepository();
      final container = ProviderContainer(
        overrides: [
          orderEntryRepositoryProvider.overrideWithValue(mockRepo),
          activeBrandProvider.overrideWith(
            () => FakeActiveBrandNotifier(sampleBrand),
          ),
        ],
      );

      container.read(cartProvider.notifier).addConfigured(sampleItem, {}, 1);
      container.read(menuChannelProvider.notifier).select(MenuChannel.dineIn);

      await tester.pumpWidget(createSubject(container));
      await tester.pumpAndSettle();

      // Tap "Review order" with empty table field
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();

      expect(mockRepo.createCallCount, 0);
      expect(
        find.text('Enter the table before reviewing a dine-in order.'),
        findsOneWidget,
      );
      expect(find.text('Table is required.'), findsOneWidget);
    },
  );

  testWidgets(
    'WT-MOB-ORDER-FLOW-007 Step 3 creates order draft via API when valid and advances to Step 4',
    (tester) async {
      final mockRepo = MockOrderEntryRepository();
      final container = ProviderContainer(
        overrides: [
          orderEntryRepositoryProvider.overrideWithValue(mockRepo),
          activeBrandProvider.overrideWith(
            () => FakeActiveBrandNotifier(sampleBrand),
          ),
        ],
      );

      container.read(cartProvider.notifier).addConfigured(sampleItem, {}, 2);
      container.read(menuChannelProvider.notifier).select(MenuChannel.dineIn);

      await tester.pumpWidget(createSubject(container));
      await tester.pumpAndSettle();

      // Enter table number
      await tester.enterText(find.byType(TextField), 'Table 12');
      await tester.pumpAndSettle();

      // Tap "Review order"
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();

      // Verify draft creation API call
      expect(mockRepo.createCallCount, 1);
      expect(mockRepo.lastCreatePayload?['reference'], 'Table 12');

      // Verify activeOrderDraftProvider has the response
      final draft = container.read(activeOrderDraftProvider);
      expect(draft, isNotNull);
      expect(draft?.orderCode, 'GC-00042');
      expect(draft?.tableReference, 'Table 12');

      // Verify navigated to Step 4 "Review order"
      expect(find.text('Review order'), findsOneWidget);
      expect(find.text('Table 12'), findsOneWidget);
      expect(find.text('Confirm and send'), findsOneWidget);
    },
  );

  testWidgets(
    'WT-MOB-ORDER-FLOW-008 Step 3 displays API error banner when draft creation fails',
    (tester) async {
      final mockRepo = MockOrderEntryRepository(
        shouldFailCreate: true,
        createErrorMessage: 'Menu item is unavailable on this channel.',
      );
      final container = ProviderContainer(
        overrides: [
          orderEntryRepositoryProvider.overrideWithValue(mockRepo),
          activeBrandProvider.overrideWith(
            () => FakeActiveBrandNotifier(sampleBrand),
          ),
        ],
      );

      container.read(cartProvider.notifier).addConfigured(sampleItem, {}, 1);
      container.read(menuChannelProvider.notifier).select(MenuChannel.dineIn);

      await tester.pumpWidget(createSubject(container));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Table 5');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();

      expect(mockRepo.createCallCount, 1);
      // Stays on Step 3 and shows server error message
      expect(
        find.text('Menu item is unavailable on this channel.'),
        findsOneWidget,
      );
      expect(find.text('Review order'), findsOneWidget);
    },
  );

  testWidgets(
    'WT-MOB-ORDER-FLOW-009 Full flow: Step 3 creates draft -> Step 4 confirms order -> Step 5 shows real kitchen ticket',
    (tester) async {
      final mockRepo = MockOrderEntryRepository();
      final container = ProviderContainer(
        overrides: [
          orderEntryRepositoryProvider.overrideWithValue(mockRepo),
          activeBrandProvider.overrideWith(
            () => FakeActiveBrandNotifier(sampleBrand),
          ),
        ],
      );

      container.read(cartProvider.notifier).addConfigured(sampleItem, {}, 1);
      container.read(menuChannelProvider.notifier).select(MenuChannel.dineIn);

      await tester.pumpWidget(createSubject(container));
      await tester.pumpAndSettle();

      // Step 3 -> Step 4
      await tester.enterText(find.byType(TextField), 'Table 9');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm and send'), findsOneWidget);

      // Step 4 -> Step 5
      await tester.tap(find.text('Confirm and send'));
      await tester.pumpAndSettle();

      expect(mockRepo.confirmCallCount, 1);

      // Step 5 Confirmation View
      expect(find.text('Kitchen ticket confirmed'), findsOneWidget);
      expect(find.text('T-042'), findsOneWidget);
      expect(find.text('GC-00042'), findsOneWidget);
      expect(find.text('Table 9'), findsOneWidget);
      expect(find.text('New order'), findsOneWidget);

      // Tapping New order clears cart and draft
      await tester.tap(find.text('New order'));
      await tester.pumpAndSettle();

      expect(container.read(cartProvider), isEmpty);
      expect(container.read(activeOrderDraftProvider), isNull);
    },
  );
}
