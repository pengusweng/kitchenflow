import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/app.dart';
import 'package:mobile/app/router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/presentation/pages/login_screen.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/availability/presentation/pages/kitchen_availability_screen.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/pages/kitchen_board_screen.dart';
import 'package:mobile/features/new_order/presentation/pages/menu_screen.dart';
import 'package:mobile/features/orders/cancel/presentation/pages/cancel_order_screen.dart';

void main() {
  test('UT-MOB-ROUTE-001 UserRole.isKitchen includes supervisor, kitchenHead, and kitchenStaff', () {
    expect(UserRole.supervisor.isKitchen, isTrue);
    expect(UserRole.kitchenHead.isKitchen, isTrue);
    expect(UserRole.kitchenStaff.isKitchen, isTrue);

    expect(UserRole.cashierStaff.isKitchen, isFalse);
    expect(UserRole.manager.isKitchen, isFalse);
    expect(UserRole.superadmin.isKitchen, isFalse);
    expect(UserRole.recipeManager.isKitchen, isFalse);
    expect(UserRole.inventoryStaff.isKitchen, isFalse);
  });

  testWidgets('WT-MOB-WIDG-003 logged-out users start on the login screen', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: App()));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets(
    'WT-MOB-ROUTE-003 supervisor login reroutes from login to the menu page',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-supervisor-token'),
            initialRoleProvider.overrideWithValue(UserRole.supervisor),
          ],
          child: const App(),
        ),
      );
      await tester.pumpAndSettle();

      // Supervisor defaults to the menu screen, but retains switcher in header
      expect(find.byType(MenuScreen), findsOneWidget);
      expect(find.byType(KitchenBoardScreen), findsNothing);
      expect(find.text('Supervisor'), findsOneWidget);
    },
  );

  testWidgets(
    'WT-MOB-ROUTE-004 kitchen staff login reroutes from login to the kitchen tickets page',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-kitchen-staff-token'),
            initialRoleProvider.overrideWithValue(UserRole.kitchenStaff),
          ],
          child: const App(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(KitchenBoardScreen), findsOneWidget);
      expect(find.byType(MenuScreen), findsNothing);
    },
  );

  testWidgets('WT-MOB-ROUTE-005 cashier staff login routes to the menu page', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialTokenProvider.overrideWithValue('mock-cashier-token'),
          initialRoleProvider.overrideWithValue(UserRole.cashierStaff),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MenuScreen), findsOneWidget);
    expect(find.byType(KitchenBoardScreen), findsNothing);
  });

  group('CancelOrder route gating', () {
    testWidgets(
      'WT-MOB-ROUTE-006 cashier staff navigating to cancel order is redirected to menu',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-cashier-token'),
            initialRoleProvider.overrideWithValue(UserRole.cashierStaff),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: const App()),
        );
        await tester.pumpAndSettle();

        container.read(routerProvider).go(AppRoutes.cancelOrder);
        await tester.pumpAndSettle();

        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutes.menu,
        );
        expect(find.byType(CancelOrderScreen), findsNothing);
        expect(find.byType(MenuScreen), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-ROUTE-007 kitchen staff navigating to cancel order is redirected to kitchen tickets',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-kitchen-token'),
            initialRoleProvider.overrideWithValue(UserRole.kitchenStaff),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: const App()),
        );
        await tester.pumpAndSettle();

        container.read(routerProvider).go(AppRoutes.cancelOrder);
        await tester.pumpAndSettle();

        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutes.kitchenTickets,
        );
        expect(find.byType(CancelOrderScreen), findsNothing);
      },
    );

    testWidgets(
      'WT-MOB-ROUTE-008 supervisor navigating to cancel order is permitted',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-supervisor-token'),
            initialRoleProvider.overrideWithValue(UserRole.supervisor),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: const App()),
        );
        await tester.pumpAndSettle();

        container.read(routerProvider).go(AppRoutes.cancelOrder);
        await tester.pumpAndSettle();

        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutes.cancelOrder,
        );
        expect(find.byType(CancelOrderScreen), findsOneWidget);
      },
    );

    testWidgets(
      'WT-MOB-ROUTE-009 superadmin navigating to cancel order is permitted',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-superadmin-token'),
            initialRoleProvider.overrideWithValue(UserRole.superadmin),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: const App()),
        );
        await tester.pumpAndSettle();

        container.read(routerProvider).go(AppRoutes.cancelOrder);
        await tester.pumpAndSettle();

        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutes.cancelOrder,
        );
        expect(find.byType(CancelOrderScreen), findsOneWidget);
      },
    );
  });

  group('Availability route gating', () {
    testWidgets(
      'WT-MOB-ROUTE-010 cashier staff navigating to availability is redirected to menu',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            initialTokenProvider.overrideWithValue('mock-cashier-token'),
            initialRoleProvider.overrideWithValue(UserRole.cashierStaff),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: const App()),
        );
        await tester.pumpAndSettle();

        container.read(routerProvider).go(AppRoutes.availability);
        await tester.pumpAndSettle();

        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutes.menu,
        );
        expect(find.byType(KitchenAvailabilityScreen), findsNothing);
        expect(find.byType(MenuScreen), findsOneWidget);
      },
    );
  });
}
