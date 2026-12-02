import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/new_order/data/seed/sample_menu.dart';
import 'package:mobile/features/new_order/presentation/pages/menu_screen.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/shared/widgets/kkfc_navigation_drawer.dart';

void main() {
  group('KkfcNavigationDrawer role visibility', () {
    testWidgets(
      'WT-MOB-NAV-001 Superadmin and Supervisor see all POS and Kitchen destinations',
      (tester) async {
        for (final role in [UserRole.superadmin, UserRole.supervisor]) {
          final container = ProviderContainer(
            overrides: [initialRoleProvider.overrideWithValue(role)],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: counterTheme,
                home: const Scaffold(
                  body: KkfcNavigationDrawer(currentPath: AppRoutes.menu),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Image &&
                  widget.image is AssetImage &&
                  (widget.image as AssetImage).assetName ==
                      'assets/images/logo_light.png',
            ),
            findsOneWidget,
          );
          expect(find.text('POINT OF SALE'), findsOneWidget);
          expect(find.text('KITCHEN'), findsOneWidget);
          expect(find.text('Menu'), findsOneWidget);
          expect(find.text('Orders'), findsOneWidget);
          expect(find.text('Kitchen Board'), findsOneWidget);
          expect(find.text('Availability'), findsOneWidget);
          expect(find.text(role.displayName), findsOneWidget);
          expect(find.text('POS & Kitchen'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'WT-MOB-NAV-002 Cashier Staff sees POS only and not Kitchen Board or Availability',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            initialRoleProvider.overrideWithValue(UserRole.cashierStaff),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: counterTheme,
              home: const Scaffold(
                body: KkfcNavigationDrawer(currentPath: AppRoutes.menu),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('POINT OF SALE'), findsOneWidget);
        expect(find.text('Menu'), findsOneWidget);
        expect(find.text('Orders'), findsOneWidget);
        expect(find.text('KITCHEN'), findsNothing);
        expect(find.text('Availability'), findsNothing);
        expect(find.text('Kitchen Board'), findsNothing);
        expect(find.text('Cashier Staff'), findsOneWidget);
        expect(find.text('Point of Sale'), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-NAV-003 Kitchen roles see Kitchen Board and Availability but not POS screens',
      (tester) async {
        for (final role in [UserRole.kitchenHead, UserRole.kitchenStaff]) {
          final container = ProviderContainer(
            overrides: [initialRoleProvider.overrideWithValue(role)],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: counterTheme,
                home: const Scaffold(
                  body: KkfcNavigationDrawer(
                    currentPath: AppRoutes.kitchenTickets,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('POINT OF SALE'), findsNothing);
          expect(find.text('Menu'), findsNothing);
          expect(find.text('Recent Orders'), findsNothing);
          expect(find.text('Kitchen Board'), findsOneWidget);
          expect(find.text('Availability'), findsOneWidget);
          expect(find.text(role.displayName), findsOneWidget);
          expect(find.text('Kitchen Display'), findsOneWidget);
        }
      },
    );
  });

  group('Header burger button integration', () {
    testWidgets(
      'WT-MOB-NAV-004 Burger button on MenuScreen opens navigation drawer, highlights active route, and navigates',
      (tester) async {
        tester.view.physicalSize = const Size(412, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final router = GoRouter(
          initialLocation: AppRoutes.menu,
          routes: [
            GoRoute(
              path: AppRoutes.menu,
              builder: (_, _) => const MenuScreen(),
            ),
            GoRoute(
              path: AppRoutes.orders,
              builder: (_, _) =>
                  const Scaffold(body: Center(child: Text('Orders Target'))),
            ),
            GoRoute(
              path: AppRoutes.kitchenTickets,
              builder: (_, _) =>
                  const Scaffold(body: Center(child: Text('Kitchen Target'))),
            ),
            GoRoute(
              path: AppRoutes.availability,
              builder: (_, _) => const Scaffold(
                body: Center(child: Text('Availability Target')),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        final container = ProviderContainer(
          overrides: [
            initialRoleProvider.overrideWithValue(UserRole.superadmin),
            menuItemsProvider.overrideWith((ref) async => sampleMenu),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: counterTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Burger icon is on the left side of AppHeader
        final burgerButton = find.byKey(
          const ValueKey('app-header-nav-button'),
        );
        expect(burgerButton, findsOneWidget);
        expect(
          tester.getTopLeft(burgerButton).dx,
          lessThan(tester.getTopLeft(find.text('Orders')).dx),
        );

        // Tap burger icon to open drawer
        await tester.tap(burgerButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kkfc-navigation-drawer')),
          findsOneWidget,
        );

        // Active 'Menu' tile has the warm-sand selected pill background
        final activeContainer = tester.widget<AnimatedContainer>(
          find.descendant(
            of: find.byKey(const ValueKey('kkfc-nav-item-menu')),
            matching: find.byType(AnimatedContainer),
          ),
        );
        expect(
          (activeContainer.decoration as BoxDecoration?)?.color,
          KkfcColors.shellSelected,
        );

        // Tapping 'Kitchen Board' closes drawer and navigates
        await tester.tap(find.byKey(const ValueKey('kkfc-nav-item-kitchen')));
        await tester.pumpAndSettle();

        expect(find.text('Kitchen Target'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('kkfc-navigation-drawer')),
          findsNothing,
        );
      },
    );
  });
}
