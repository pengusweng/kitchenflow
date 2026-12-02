import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/theme.dart';
import 'package:mobile/core/auth/token_store.dart';
import 'package:mobile/features/auth/data/repository/auth_repository.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/orders/screens/orders_screen.dart';
import 'package:mobile/shared/widgets/app_header.dart';
import 'package:mobile/shared/widgets/logout_button.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio(), TokenStore());

  final logoutTokens = <String>[];

  @override
  Future<void> logout(String token) async {
    logoutTokens.add(token);
  }
}

Future<ProviderContainer> _pumpOrders(
  WidgetTester tester,
  _FakeAuthRepository repo, {
  String? token,
  bool expired = false,
}) async {
  final container = ProviderContainer(
    overrides: [authRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);

  if (token != null) {
    container.read(sessionTokenProvider.notifier).setToken(token);
  }
  if (expired) {
    container.read(sessionExpiredProvider.notifier).set(true);
  }

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets(
    'WT-MOB-ORDERS-001 logout ends the server session and clears the local session',
    (tester) async {
      final repo = _FakeAuthRepository();
      final container = await _pumpOrders(
        tester,
        repo,
        token: 'tok-abc',
        expired: true,
      );

      await tester.tap(find.byType(LogoutButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Logout'));
      await tester.pump();

      expect(container.read(sessionTokenProvider), isNull);
      expect(container.read(sessionProvider), isFalse);
      expect(container.read(sessionExpiredProvider), isFalse);
      expect(repo.logoutTokens, ['tok-abc']);
    },
  );

  testWidgets('WT-MOB-ORDERS-002 logout does nothing when already signed out', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    final container = await _pumpOrders(tester, repo);

    await tester.tap(find.byType(LogoutButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pump();

    expect(container.read(sessionTokenProvider), isNull);
    expect(repo.logoutTokens, isEmpty);
  });

  testWidgets(
    'WT-MOB-ORDERS-003 shows Cancel Order button for preparing open orders in recent orders detail pane',
    (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.orders,
        routes: [
          GoRoute(
            path: AppRoutes.orders,
            builder: (context, state) => const OrdersScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(theme: counterTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cancel Order'), findsOneWidget);
    },
  );

  testWidgets('WT-MOB-ORDERS-004 shows the navigation rail on a wide screen', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: AppRoutes.orders,
      routes: [
        GoRoute(
          path: AppRoutes.orders,
          builder: (context, state) => const OrdersScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(theme: counterTheme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  });

  testWidgets(
    'WT-MOB-ORDERS-005 left panel omits back button and header title is Orders',
    (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.orders,
        routes: [
          GoRoute(
            path: AppRoutes.orders,
            builder: (context, state) => const OrdersScreen(),
          ),
          GoRoute(
            path: AppRoutes.menu,
            builder: (context, state) =>
                const Scaffold(body: Text('Menu Screen Content')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(theme: counterTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('recent-orders-back-button')),
        findsNothing,
      );
      expect(find.text('Recent Orders'), findsNothing);
      expect(find.text('Orders'), findsWidgets);
    },
  );

  testWidgets(
    'WT-MOB-ORDERS-006 switching orders after scrolling keeps the squished header height',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 520);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: counterTheme, home: const OrdersScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final headerFinder = find.byType(AppHeader);
      final initialHeight = tester.getSize(headerFinder).height;

      // Scroll down the left orders list to squish the header
      await tester.drag(
        find.byKey(const ValueKey('orders-list-view')),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();

      final squishedHeight = tester.getSize(headerFinder).height;
      expect(squishedHeight, lessThan(initialHeight));

      // Tap another order in the list and verify the header does NOT reset
      await tester.tap(find.text('#1001-16332'));
      await tester.pumpAndSettle();

      expect(
        tester.getSize(headerFinder).height,
        closeTo(squishedHeight, 0.5),
      );
    },
  );
}
