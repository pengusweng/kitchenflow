import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models/user_role.dart';
import '../features/auth/providers/session_provider.dart';
import '../features/auth/presentation/pages/login_screen.dart';
import '../features/new_order/presentation/pages/menu_screen.dart';
import '../features/new_order/presentation/pages/mobile_order_flow_screen.dart';
import '../features/orders/screens/orders_screen.dart';
import '../features/availability/presentation/pages/kitchen_availability_screen.dart';
import '../features/order_entry/data/models/order_confirmed_view_data.dart';
import '../features/order_entry/data/models/order_not_sent_view_data.dart';
import '../features/order_entry/data/models/duplicate_platform_order_view_data.dart';
import '../features/order_entry/data/models/order_entry_view_data.dart';
import '../features/order_entry/presentation/pages/order_confirmed_screen.dart';
import '../features/order_entry/presentation/pages/order_not_sent_screen.dart';
import '../features/order_entry/presentation/pages/duplicate_platform_order_screen.dart';
import '../features/order_entry/presentation/pages/order_entry_screen.dart';
import '../features/order_entry/presentation/pages/platform_reference_screen.dart';

import '../features/orders/cancel/presentation/pages/cancel_order_screen.dart';
import '../features/orders/checkout/presentation/pages/checkout_screen.dart';
import '../features/orders/data/models/recent_order.dart';
import '../features/kitchen/kitchen_board/presentation/pages/kitchen_board_screen.dart';
import 'routes.dart';
import 'theme/tokens.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<bool>(sessionProvider, (_, _) => refresh.value++);
  ref.listen<UserRole?>(userRoleProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: refresh,
    redirect: (context, state) {
      final isLoggedIn = ref.read(sessionProvider);
      final role = ref.read(userRoleProvider);
      final onLogin = state.matchedLocation == AppRoutes.login;

      if (!isLoggedIn && !onLogin) {
        return AppRoutes.login;
      }

      final canAccessPos = role?.canAccessPos ?? true;
      final canAccessKitchen = role?.canAccessKitchenBoard ?? false;
      final onKitchenPage =
          state.matchedLocation == AppRoutes.kitchenTickets ||
          state.matchedLocation == AppRoutes.availability;

      if (isLoggedIn && onLogin) {
        return canAccessPos ? AppRoutes.menu : AppRoutes.kitchenTickets;
      }

      if (isLoggedIn) {
        // Kitchen staff / kitchen head can only see the kitchen tickets and availability pages.
        // Supervisors and superadmins may switch between POS and KDS.
        if (!canAccessPos && !onKitchenPage) {
          return AppRoutes.kitchenTickets;
        }

        // Roles without kitchen access must never see the kitchen tickets page.
        if (!canAccessKitchen &&
            state.matchedLocation == AppRoutes.kitchenTickets) {
          return AppRoutes.menu;
        }

        // Only supervisors and superadmins may access the cancel order screen.
        if (state.matchedLocation == AppRoutes.cancelOrder &&
            role != null &&
            !role.canCancelOrder) {
          return AppRoutes.menu;
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: LoginScreen(),
          transitionDuration: const Duration(milliseconds: 320),
          reverseTransitionDuration: const Duration(milliseconds: 240),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
              ),
              child: child,
            );
          },
        ),
      ),
      GoRoute(
        path: AppRoutes.kitchenTickets,
        builder: (context, state) => const KitchenBoardScreen(),
      ),
      GoRoute(
        path: AppRoutes.menu,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: const MenuScreen(),
          transitionDuration: KkfcMotion.durLayout,
          reverseTransitionDuration: KkfcMotion.durScreen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (MediaQuery.disableAnimationsOf(context)) {
              return child;
            }
            final inCurve = CurvedAnimation(
              parent: animation,
              curve: KkfcMotion.easeOut,
              reverseCurve: KkfcMotion.easeIn,
            );
            final secondaryCurved = CurvedAnimation(
              parent: secondaryAnimation,
              curve: KkfcMotion.easeOut,
              reverseCurve: KkfcMotion.easeIn,
            );

            // Primary entrance: smooth subtle vertical lift & fade
            Widget content = FadeTransition(
              opacity: inCurve,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.0, 0.025),
                  end: Offset.zero,
                ).animate(inCurve),
                child: child,
              ),
            );

            // Coordinated parallax exit when pushing deeper (e.g. to Recent Orders):
            // Menu subtly steps back 4% to the left and softly dims to 0.88 opacity
            return SlideTransition(
              position: Tween<Offset>(
                begin: Offset.zero,
                end: const Offset(-0.04, 0.0),
              ).animate(secondaryCurved),
              child: FadeTransition(
                opacity: Tween<double>(
                  begin: 1.0,
                  end: 0.88,
                ).animate(secondaryCurved),
                child: content,
              ),
            );
          },
        ),
      ),
      GoRoute(
        path: AppRoutes.mobileOrderFlow,
        pageBuilder: (context, state) {
          final extra = state.extra;
          final initialStep =
              extra is Map<String, dynamic> && extra['initialStep'] is int
              ? extra['initialStep'] as int
              : 3;
          return CustomTransitionPage<void>(
            key: state.pageKey,
            child: MobileOrderFlowScreen(initialStep: initialStep),
            transitionDuration: KkfcMotion.durLayout,
            reverseTransitionDuration: KkfcMotion.durScreen,
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  if (MediaQuery.disableAnimationsOf(context)) {
                    return child;
                  }

                  final moveCurve = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                    reverseCurve: Curves.easeInCubic,
                  );
                  final fadeCurve = CurvedAnimation(
                    parent: animation,
                    curve: const Interval(0.0, 0.70, curve: Curves.easeOut),
                    reverseCurve: const Interval(
                      0.15,
                      1.0,
                      curve: Curves.easeIn,
                    ),
                  );

                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.07, 0.0),
                      end: Offset.zero,
                    ).animate(moveCurve),
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.985,
                        end: 1.0,
                      ).animate(moveCurve),
                      child: FadeTransition(
                        opacity: fadeCurve,
                        child: AnimatedBuilder(
                          animation: animation,
                          builder: (context, content) {
                            final inFlight =
                                animation.value > 0.0 && animation.value < 1.0;
                            if (!inFlight) {
                              return content!;
                            }
                            final shadowStrength =
                                (1.0 - (animation.value - 0.5).abs() * 2.0)
                                    .clamp(0.0, 1.0);
                            return DecoratedBox(
                              decoration: BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: KkfcElevation.shadowColor.withValues(
                                      alpha: 0.16 * shadowStrength,
                                    ),
                                    blurRadius: 28.0,
                                    offset: const Offset(-6.0, 0.0),
                                  ),
                                ],
                              ),
                              child: content,
                            );
                          },
                          child: child,
                        ),
                      ),
                    ),
                  );
                },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.orders,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: const OrdersScreen(),
          transitionDuration: KkfcMotion.durLayout,
          reverseTransitionDuration: KkfcMotion.durScreen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (MediaQuery.disableAnimationsOf(context)) {
              return child;
            }
            final inCurve = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            final secondaryCurved = CurvedAnimation(
              parent: secondaryAnimation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );

            // Primary entrance from Menu: lateral slide from right (+6%) with fade in
            final Widget content = FadeTransition(
              opacity: inCurve,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.06, 0.0),
                  end: Offset.zero,
                ).animate(inCurve),
                child: child,
              ),
            );

            // Coordinated depth parallax when pushing deeper (e.g. to Checkout):
            // Recent Orders glides slightly left, subtly recedes in scale, and softly dims.
            return SlideTransition(
              position: Tween<Offset>(
                begin: Offset.zero,
                end: const Offset(-0.04, 0.0),
              ).animate(secondaryCurved),
              child: ScaleTransition(
                scale: Tween<double>(
                  begin: 1.0,
                  end: 0.985,
                ).animate(secondaryCurved),
                child: FadeTransition(
                  opacity: Tween<double>(
                    begin: 1.0,
                    end: 0.86,
                  ).animate(secondaryCurved),
                  child: content,
                ),
              ),
            );
          },
        ),
      ),
      GoRoute(
        path: AppRoutes.cancelOrder,
        builder: (context, state) {
          // Live mode is opt-in: /orders/cancel?orderId=<uuid>[&orderCode=GC-00001]
          // Without orderId the screen runs the demo states with sample data.
          final query = state.uri.queryParameters;
          return CancelOrderScreen(
            brandId: query['brandId'],
            orderId: query['orderId'],
            orderCode: query['orderCode'],
            ticketNumber: query['ticketNumber'],
          );
        },
      ),
      GoRoute(
        path: AppRoutes.checkout,
        pageBuilder: (context, state) {
          final extra = state.extra;
          final order = extra is RecentOrder ? extra : null;
          return CustomTransitionPage<void>(
            key: state.pageKey,
            child: CheckoutScreen(order: order),
            transitionDuration: KkfcMotion.durLayout,
            reverseTransitionDuration: KkfcMotion.durScreen,
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  if (MediaQuery.disableAnimationsOf(context)) {
                    return child;
                  }

                  final moveCurve = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                    reverseCurve: Curves.easeInCubic,
                  );
                  final fadeCurve = CurvedAnimation(
                    parent: animation,
                    curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
                    reverseCurve: const Interval(
                      0.2,
                      1.0,
                      curve: Curves.easeIn,
                    ),
                  );

                  // Subtle navy elevation shadow along the incoming edge while in flight
                  // so Checkout feels like a physical surface gliding over Recent Orders.
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.08, 0.0),
                      end: Offset.zero,
                    ).animate(moveCurve),
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.985,
                        end: 1.0,
                      ).animate(moveCurve),
                      child: FadeTransition(
                        opacity: fadeCurve,
                        child: AnimatedBuilder(
                          animation: animation,
                          builder: (context, content) {
                            final inFlight =
                                animation.value > 0.0 && animation.value < 1.0;
                            if (!inFlight) {
                              return content!;
                            }
                            final shadowStrength =
                                (1.0 - (animation.value - 0.5).abs() * 2.0)
                                    .clamp(0.0, 1.0);
                            return DecoratedBox(
                              decoration: BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: KkfcElevation.shadowColor.withValues(
                                      alpha: 0.16 * shadowStrength,
                                    ),
                                    blurRadius: 28.0,
                                    offset: const Offset(-6.0, 0.0),
                                  ),
                                ],
                              ),
                              child: content,
                            );
                          },
                          child: child,
                        ),
                      ),
                    ),
                  );
                },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.availability,
        builder: (context, state) => const KitchenAvailabilityScreen(),
      ),
      GoRoute(
        path: AppRoutes.orderEntry,
        builder: (context, state) {
          final data = state.extra;
          return data is OrderEntryViewData
              ? OrderEntryScreen(data: data)
              : const OrderEntryScreen();
        },
      ),
      GoRoute(
        path: AppRoutes.orderConfirmed,
        builder: (context, state) {
          final data = state.extra;
          return OrderConfirmedScreen(
            data: data is OrderConfirmedViewData
                ? data
                : OrderConfirmedViewData.sample,
            onNewOrder: () => context.go(AppRoutes.menu),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.orderNotSent,
        builder: (context, state) {
          final data = state.extra;
          return OrderNotSentScreen(
            data: data is OrderNotSentViewData
                ? data
                : OrderNotSentViewData.sample,
            onEditOrder: () => context.go(AppRoutes.menu),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.duplicatePlatformOrder,
        builder: (context, state) {
          final data = state.extra;
          return DuplicatePlatformOrderScreen(
            data: data is DuplicatePlatformOrderViewData
                ? data
                : DuplicatePlatformOrderViewData.sample,
            onBackToOrder: () => context.go(AppRoutes.menu),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.platformReference,
        builder: (context, state) => const PlatformReferenceScreen(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
