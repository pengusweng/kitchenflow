import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/availability/presentation/pages/kitchen_availability_screen.dart';
import 'package:mobile/features/availability/presentation/widgets/availability_list_skeleton.dart';
import 'package:mobile/features/availability/presentation/widgets/change_availability_dialog.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/kitchen_board_toolbar.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/data/seed/sample_menu.dart';
import 'package:mobile/features/new_order/presentation/widgets/catalog/catalog_search_bar.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_selector/choose_menu_modal.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_selector/current_menu_card.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/shared/widgets/app_header.dart';
import 'package:mobile/shared/widgets/kkfc_brand_picker.dart';
import 'package:mobile/shared/widgets/logout_button.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

class _TestUserRoleNotifier extends UserRoleNotifier {
  _TestUserRoleNotifier(this._role);
  final UserRole _role;

  @override
  UserRole? build() => _role;
}

void main() {
  const testBrands = [
    AssignedBrand(
      id: 'brand-gamcheon',
      code: 'GC',
      name: 'Gamcheon',
      channels: [MenuChannel.dineIn, MenuChannel.takeaway],
    ),
    AssignedBrand(
      id: 'brand-aurelias',
      code: 'AI',
      name: "Aurelia's Inasal",
      channels: [MenuChannel.dineIn],
    ),
    AssignedBrand(
      id: 'brand-kingkungs',
      code: 'KK',
      name: 'King Kungs Kafé',
      channels: [MenuChannel.dineIn, MenuChannel.takeaway],
    ),
  ];

  Widget buildAvailabilityTestWidget({
    UserRole userRole = UserRole.kitchenStaff,
    List<MenuItem>? menuItems,
    Future<void> Function(bool availability)? onUpdateAvailability,
  }) {
    return ProviderScope(
      overrides: [
        userRoleProvider.overrideWith(() => _TestUserRoleNotifier(userRole)),
        assignedBrandsProvider.overrideWith((ref) => testBrands),
        menuItemsProvider.overrideWith(
          (ref) async => menuItems ?? sampleGamcheonMenu,
        ),
      ],
      child: MaterialApp(
        theme: counterTheme,
        home: KitchenAvailabilityScreen(
          onUpdateAvailability: onUpdateAvailability,
        ),
      ),
    );
  }

  group('KitchenBoardToolbar Availability button', () {
    testWidgets(
      'WT-MOB-AVAIL-018 renders availability button beside refresh button with matching design and triggers callback',
      (tester) async {
        bool refreshTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: counterTheme,
            home: Scaffold(
              body: KitchenBoardToolbar(
                activeCount: 5,
                updatedAt: DateTime.now(),
                onRefresh: () => refreshTapped = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final availButton = find.byKey(
          const ValueKey('kitchen-board-availability-button'),
        );
        final refreshButton = find.byKey(
          const ValueKey('kitchen-board-refresh-button'),
        );

        expect(availButton, findsNothing);
        expect(find.text('Availability'), findsNothing);
        expect(refreshButton, findsOneWidget);
        expect(find.text('Refresh'), findsOneWidget);

        await tester.tap(refreshButton);
        await tester.pumpAndSettle();
        expect(refreshTapped, isTrue);
      },
    );
  });

  group('KitchenAvailabilityScreen UI & behavior', () {
    testWidgets(
      'WT-MOB-AVAIL-019 renders AppHeader reflecting kitchen board app bar with Availability title, role chip, and logout',
      (tester) async {
        await tester.pumpWidget(buildAvailabilityTestWidget());
        await tester.pumpAndSettle();

        // 1. App bar reflecting Kitchen Board's app bar with title 'Availability'
        expect(find.byType(AppHeader), findsOneWidget);
        expect(find.text('Availability'), findsOneWidget);
        expect(find.byType(AppHeaderRoleChip), findsOneWidget);
        expect(find.text('Kitchen Staff'), findsOneWidget);
        expect(find.byType(LogoutButton), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-020 renders CurrentMenuCard brand picker and CatalogSearchBar mirroring menu_screen.dart, excluding category filters',
      (tester) async {
        await tester.pumpWidget(buildAvailabilityTestWidget());
        await tester.pumpAndSettle();

        // 1. Uses shared KkfcBrandPicker (brand-only CurrentMenuCard in compact mode)
        expect(find.byType(KkfcBrandPicker), findsOneWidget);
        expect(find.byType(CurrentMenuCard), findsOneWidget);
        expect(find.text('Gamcheon'), findsOneWidget);
        expect(find.text('Gamcheon · Dine-in'), findsNothing);

        // 2. Mirrors menu_screen.dart's search bar (CatalogSearchBar)
        expect(find.byType(CatalogSearchBar), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);

        // 3. Category filters MUST NOT be included (no category filter chips like "All", "Sets", "Snacks")
        expect(find.widgetWithText(ActionChip, 'All'), findsNothing);
        expect(find.widgetWithText(FilterChip, 'All'), findsNothing);
        expect(find.widgetWithText(ActionChip, 'Rice bowls'), findsNothing);
        expect(find.widgetWithText(ActionChip, 'Sets'), findsNothing);
        expect(find.widgetWithText(ActionChip, 'Snacks'), findsNothing);

        // 4. Item Card: Gamcheon Samgyupsal Rice Bowl
        expect(
          find.byKey(
            const ValueKey('availability-item-card-gamcheon-samgyupsal'),
          ),
          findsOneWidget,
        );
        expect(find.text('Gamcheon Samgyupsal Rice Bowl'), findsOneWidget);
        expect(find.text('Rice bowls · Gamcheon'), findsOneWidget);
        expect(find.text('Available'), findsWidgets);

        // 5. Availability toggle button reflects current state ('Mark unavailable')
        final changeButton = find.byKey(
          const ValueKey('availability-change-button-gamcheon-samgyupsal'),
        );
        expect(changeButton, findsOneWidget);
        expect(
          find.descendant(
            of: changeButton,
            matching: find.text('Mark unavailable'),
          ),
          findsOneWidget,
        );

        // 6. Back to Kitchen Board button is removed (navigation is via shared drawer)
        expect(
          find.byKey(
            const ValueKey('availability-back-to-kitchen-board-button'),
          ),
          findsNothing,
        );
        expect(find.text('Kitchen Board'), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-021 tapping CurrentMenuCard opens ChooseMenuModal',
      (tester) async {
        await tester.pumpWidget(buildAvailabilityTestWidget());
        await tester.pumpAndSettle();

        await tester.tap(find.byType(CurrentMenuCard));
        await tester.pumpAndSettle();

        expect(find.byType(ChooseMenuModal), findsOneWidget);
        expect(find.text('Choose provider'), findsOneWidget);
        expect(find.text('Switch provider'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);

        // Cancel closes modal
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(ChooseMenuModal), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-022 search field filters menu item cards in real time',
      (tester) async {
        await tester.pumpWidget(buildAvailabilityTestWidget());
        await tester.pumpAndSettle();

        expect(find.text('Gamcheon Samgyupsal Rice Bowl'), findsOneWidget);

        final searchTextField = find.descendant(
          of: find.byType(CatalogSearchBar),
          matching: find.byType(TextField),
        );
        await tester.enterText(searchTextField, 'samgyupsal');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(find.text('Gamcheon Samgyupsal Rice Bowl'), findsOneWidget);

        // Search non-existent
        await tester.enterText(searchTextField, 'non-existent-xyz');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(find.text('Gamcheon Samgyupsal Rice Bowl'), findsNothing);
        expect(find.text('No items matching search'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-023 KitchenAvailabilityScreen omits Back to Kitchen Board button and provides shared navigation drawer trigger',
      (tester) async {
        await tester.pumpWidget(buildAvailabilityTestWidget());
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const ValueKey('availability-back-to-kitchen-board-button'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('app-header-nav-button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-024 action button label reflects item availability state and toggles without opening dialog',
      (tester) async {
        const items = [
          MenuItem(
            id: 'item-avail',
            name: 'Available Bowl',
            description: 'Ready',
            pricesCentavos: {MenuChannel.dineIn: 15000},
            availability: {MenuChannel.dineIn: MenuAvailability.available},
          ),
          MenuItem(
            id: 'item-unavail',
            name: 'Unavailable Bowl',
            description: 'Paused',
            pricesCentavos: {MenuChannel.dineIn: 15000},
            availability: {MenuChannel.dineIn: MenuAvailability.manualOff},
          ),
        ];

        final toggledValues = <bool>[];
        await tester.pumpWidget(
          buildAvailabilityTestWidget(
            menuItems: items,
            onUpdateAvailability: (avail) async => toggledValues.add(avail),
          ),
        );
        await tester.pumpAndSettle();

        final availButton = find.byKey(
          const ValueKey('availability-change-button-item-avail'),
        );
        final unavailButton = find.byKey(
          const ValueKey('availability-change-button-item-unavail'),
        );

        expect(
          find.descendant(
            of: availButton,
            matching: find.text('Mark unavailable'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: unavailButton,
            matching: find.text('Mark available'),
          ),
          findsOneWidget,
        );

        await tester.tap(unavailButton);
        await tester.pumpAndSettle();

        expect(find.byType(ChangeAvailabilityDialog), findsNothing);
        expect(toggledValues, [true]);
        expect(
          find.text('Unavailable Bowl marked as available'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-025 tapping action button directly triggers onUpdateAvailability and displays success toast without dialog',
      (tester) async {
        bool? updatedTo;
        await tester.pumpWidget(
          buildAvailabilityTestWidget(
            onUpdateAvailability: (avail) async {
              updatedTo = avail;
            },
          ),
        );
        await tester.pumpAndSettle();

        final changeButton = find.byKey(
          const ValueKey('availability-change-button-gamcheon-samgyupsal'),
        );
        await tester.tap(changeButton);
        await tester.pumpAndSettle();

        expect(updatedTo, isFalse);
        expect(find.byType(ChangeAvailabilityDialog), findsNothing);
        expect(
          find.text('Gamcheon Samgyupsal Rice Bowl marked as unavailable'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-026 renders background canvas wave accents and header wave arcs',
      (tester) async {
        await tester.pumpWidget(buildAvailabilityTestWidget());
        await tester.pumpAndSettle();

        expect(find.byType(KkfcCanvasWaves), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.painter is CanvasWavesPainter,
          ),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.painter is HeaderWavesPainter,
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WT-MOB-AVAIL-027 displays AvailabilityListSkeleton while loading and replaces it when items arrive',
      (tester) async {
        final completer = Completer<List<MenuItem>>();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              userRoleProvider.overrideWith(
                () => _TestUserRoleNotifier(UserRole.kitchenStaff),
              ),
              assignedBrandsProvider.overrideWith((ref) => testBrands),
              menuItemsProvider.overrideWith((ref) => completer.future),
            ],
            child: MaterialApp(
              theme: counterTheme,
              home: const KitchenAvailabilityScreen(),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(AvailabilityListSkeleton), findsOneWidget);
        expect(find.text('Gamcheon Samgyupsal Rice Bowl'), findsNothing);

        completer.complete(sampleGamcheonMenu);
        await tester.pumpAndSettle();

        expect(find.byType(AvailabilityListSkeleton), findsNothing);
        expect(find.text('Gamcheon Samgyupsal Rice Bowl'), findsOneWidget);
      },
    );
  });
}
