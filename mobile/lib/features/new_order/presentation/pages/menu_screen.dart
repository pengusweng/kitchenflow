import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/presentation/widgets/cart_bar.dart';
import 'package:mobile/features/new_order/presentation/widgets/cart_panel/cart_panel.dart';
import 'package:mobile/features/new_order/presentation/widgets/catalog/menu_catalog_view.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
import 'package:mobile/shared/widgets/app_header.dart';
import 'package:mobile/shared/widgets/kkfc_scaffold.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// Screen breakpoint for wide tablet/desktop layout vs single-column phone layout.
const double _kWideBreakpoint = 850.0;

/// Scroll distance over which the menu header squishes from expanded to compact.
const double _kHeaderCollapseDistance = 84.0;
const double _kMobileHeaderExpandedHeight = 72.0;
const double _kMobileHeaderCollapsedHeight = 44.0;
const double _kWideHeaderExpandedHeight = 76.0;
const double _kWideHeaderCollapsedHeight = 48.0;
const double _kHeaderCollapsedScale = 0.94;
const double _kSheetExpandedRadius = 24.0;
const double _kSheetCollapsedRadius = 14.0;

/// The revamped New Order / Orders screen matching the modern KKFC POS design.
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const KkfcScaffold(
      topSafeArea: false,
      bottomSafeArea: false,
      statusBarIconBrightness: Brightness.light,
      body: _ResponsiveMenuLayout(),
    );
  }
}

class _ResponsiveMenuLayout extends ConsumerStatefulWidget {
  const _ResponsiveMenuLayout();

  @override
  ConsumerState<_ResponsiveMenuLayout> createState() =>
      _ResponsiveMenuLayoutState();
}

class _ResponsiveMenuLayoutState extends ConsumerState<_ResponsiveMenuLayout>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _entranceController;
  late final Animation<double> _headerFade;
  late final Animation<Offset> _headerSlide;
  late final Animation<double> _catalogFade;
  late final Animation<Offset> _catalogSlide;
  late final Animation<double> _cartPanelFade;
  late final Animation<Offset> _cartPanelSlide;
  final ValueNotifier<double> _headerCollapse = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );

    // Choreographed entrance:
    // 1. App Header drops down subtly and fades in
    _headerFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.60, curve: Curves.easeOut),
    );
    _headerSlide =
        Tween<Offset>(
          begin: const Offset(0.0, -0.06),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
          ),
        );

    // 2. Catalog view rises up smoothly and dissolves in
    _catalogFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.10, 0.85, curve: Curves.easeOut),
    );
    _catalogSlide =
        Tween<Offset>(begin: const Offset(0.0, 0.04), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.10, 0.90, curve: Curves.easeOutCubic),
          ),
        );

    // 3. Tablet/Desktop Cart Panel glides in from the right edge
    _cartPanelFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.18, 1.0, curve: Curves.easeOut),
    );
    _cartPanelSlide =
        Tween<Offset>(begin: const Offset(0.06, 0.0), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.18, 1.0, curve: Curves.easeOutCubic),
          ),
        );

    _entranceController.forward();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _entranceController.dispose();
    _headerCollapse.dispose();
    super.dispose();
  }

  void _updateCollapseFromMetrics(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    final next = (metrics.pixels / _kHeaderCollapseDistance).clamp(0.0, 1.0);
    if ((next - _headerCollapse.value).abs() > 0.002) {
      _headerCollapse.value = next;
    }
  }

  bool _handleCatalogScroll(ScrollNotification notification) {
    if (notification.depth == 0) {
      _updateCollapseFromMetrics(notification.metrics);
    }
    return false;
  }

  bool _handleCatalogMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0) {
      _updateCollapseFromMetrics(notification.metrics);
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(brandsListProvider);
      ref.invalidate(menuItemsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= _kWideBreakpoint;
    final cartCount = ref.watch(cartCountProvider);
    final viewPadding = MediaQuery.paddingOf(context);
    final topInset = viewPadding.top;
    final bottomInset = viewPadding.bottom;

    final expandedHeaderHeight = isWide
        ? _kWideHeaderExpandedHeight
        : _kMobileHeaderExpandedHeight;
    final collapsedHeaderHeight = isWide
        ? _kWideHeaderCollapsedHeight
        : _kMobileHeaderCollapsedHeight;

    // Safe clearance when floating CartBar or floating Recent Orders button is present on phone
    final bottomPadding = (!isWide && cartCount > 0)
        ? (80.0 + bottomInset)
        : (72.0 + bottomInset);

    final mainBody = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left / Center catalog
        Expanded(
          child: SlideTransition(
            position: _catalogSlide,
            child: FadeTransition(
              opacity: _catalogFade,
              child: Stack(
                children: [
                  // Fluid organic wave landscape & hand-crafted contours from the KKFC design system
                  const Positioned.fill(child: KkfcCanvasWaves()),

                  Positioned.fill(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _handleCatalogScroll,
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: _handleCatalogMetrics,
                        child: MenuCatalogView(
                          isWide: isWide,
                          bottomPadding: bottomPadding,
                        ),
                      ),
                    ),
                  ),

                  // Floating "Recent orders" button with slightly transparent background
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    bottom: (!isWide && cartCount > 0)
                        ? (76.0 + bottomInset)
                        : (20.0 + bottomInset),
                    right: isWide ? 24.0 : 16.0,
                    child: FloatingActionButton.extended(
                      key: const ValueKey('recent-orders-floating-button'),
                      heroTag: 'recent-orders-fab',
                      elevation: 3,
                      highlightElevation: 1,
                      backgroundColor: KkfcColors.shell.withValues(alpha: 0.85),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24.0),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.15),
                          width: 1.0,
                        ),
                      ),
                      icon: const Icon(Icons.receipt_long_outlined, size: 20.0),
                      label: const Text(
                        'Recent orders',
                        style: TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                      onPressed: () {
                        ref.read(recentOrdersProvider.notifier).refresh();
                        if (GoRouter.maybeOf(context) != null) {
                          context.push(AppRoutes.orders);
                        }
                      },
                    ),
                  ),

                  // Phone-only floating cart bar
                  if (!isWide)
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: CartBar(),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Tablet / Desktop-only right cart panel
        if (isWide)
          SlideTransition(
            position: _cartPanelSlide,
            child: FadeTransition(
              opacity: _cartPanelFade,
              child: const SizedBox(width: 380.0, child: CartPanel()),
            ),
          ),
      ],
    );

    return ColoredBox(
      color: KkfcColors.shell,
      child: Column(
        children: [
          // Collapsible navy app header with entrance transition
          SlideTransition(
            position: _headerSlide,
            child: FadeTransition(
              opacity: _headerFade,
              child: ValueListenableBuilder<double>(
                valueListenable: _headerCollapse,
                builder: (context, t, _) {
                  final currentHeight = lerpDouble(
                    expandedHeaderHeight,
                    collapsedHeaderHeight,
                    t,
                  )!;
                  final contentScale = lerpDouble(
                    1.0,
                    _kHeaderCollapsedScale,
                    t,
                  )!;
                  return AppHeader(
                    title: 'Orders',
                    compact: !isWide,
                    height: currentHeight,
                    topPadding: topInset,
                    contentScale: contentScale,
                  );
                },
              ),
            ),
          ),

          // Curved content sheet rising over the navy shell on mobile and iPad
          Expanded(
            child: ValueListenableBuilder<double>(
              valueListenable: _headerCollapse,
              builder: (context, t, child) {
                final sheetRadius = lerpDouble(
                  _kSheetExpandedRadius,
                  _kSheetCollapsedRadius,
                  t,
                )!;
                return ClipRRect(
                  key: const ValueKey('menu-curved-sheet'),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(sheetRadius),
                  ),
                  child: child,
                );
              },
              child: mainBody,
            ),
          ),
        ],
      ),
    );
  }
}
