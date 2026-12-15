import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// A single navigable screen entry inside [KkfcNavigationDrawer].
@immutable
class KkfcNavDestination {
  const KkfcNavDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.route,
    required this.matchPrefixes,
  });

  final String id;
  final String label;
  final IconData icon;
  final String route;
  final List<String> matchPrefixes;

  bool matchesPath(String? path) {
    if (path == null || path.isEmpty) return false;
    for (final prefix in matchPrefixes) {
      if (path == prefix || path.startsWith('$prefix/')) {
        return true;
      }
    }
    return false;
  }
}

/// A titled group of destinations inside [KkfcNavigationDrawer].
@immutable
class KkfcNavSection {
  const KkfcNavSection({required this.title, required this.destinations});

  final String title;
  final List<KkfcNavDestination> destinations;
}

/// Returns the navigation sections accessible to [role], matching the
/// authorization rules in `router.dart` and [UserRole].
List<KkfcNavSection> kkfcNavSectionsForRole(UserRole? role) {
  final canAccessPos = role?.canAccessPos ?? true;
  final canAccessKitchen = role?.canAccessKitchenBoard ?? false;

  final sections = <KkfcNavSection>[];

  if (canAccessPos) {
    sections.add(
      const KkfcNavSection(
        title: 'POINT OF SALE',
        destinations: [
          KkfcNavDestination(
            id: 'menu',
            label: 'Menu',
            icon: Icons.restaurant_menu_rounded,
            route: AppRoutes.menu,
            matchPrefixes: [
              AppRoutes.menu,
              AppRoutes.mobileOrderFlow,
              AppRoutes.orderEntry,
            ],
          ),
          KkfcNavDestination(
            id: 'orders',
            label: 'Orders',
            icon: Icons.receipt_long_outlined,
            route: AppRoutes.orders,
            matchPrefixes: [AppRoutes.orders],
          ),
        ],
      ),
    );
  }

  final canAccessAvailability = role?.canAccessAvailability ?? true;
  final kitchenDestinations = <KkfcNavDestination>[
    if (canAccessKitchen)
      const KkfcNavDestination(
        id: 'kitchen',
        label: 'Kitchen Board',
        icon: Icons.soup_kitchen_outlined,
        route: AppRoutes.kitchenTickets,
        matchPrefixes: [AppRoutes.kitchenTickets],
      ),
    if (canAccessAvailability)
      const KkfcNavDestination(
        id: 'availability',
        label: 'Availability',
        icon: Icons.ramen_dining_outlined,
        route: AppRoutes.availability,
        matchPrefixes: [AppRoutes.availability],
      ),
  ];

  if (kitchenDestinations.isNotEmpty) {
    sections.add(
      KkfcNavSection(title: 'KITCHEN', destinations: kitchenDestinations),
    );
  }

  return sections;
}

/// Shared dark-navy navigation panel matching the KKFC sidebar design system.
///
/// Displays only the screens the signed-in user's [UserRole] is allowed to
/// access, highlights the active route with the warm-sand pill, and shows the
/// current user role profile in the footer.
class KkfcNavigationDrawer extends ConsumerWidget {
  const KkfcNavigationDrawer({
    super.key,
    this.currentPath,
    this.onDestinationSelected,
  }) : _isModalOverlay = false;

  const KkfcNavigationDrawer._modalOverlay({
    this.currentPath,
    this.onDestinationSelected,
  }) : _isModalOverlay = true;

  /// Optional explicit route path override (useful in tests without GoRouter).
  final String? currentPath;

  /// Optional callback invoked when a destination is tapped.
  /// Defaults to closing the drawer and navigating with `GoRouter.go`.
  final ValueChanged<KkfcNavDestination>? onDestinationSelected;

  final bool _isModalOverlay;

  static const double drawerWidth = 268.0;

  /// Presents [KkfcNavigationDrawer] as a left-aligned slide-in overlay for
  /// screens whose [Scaffold.drawer] is already reserved for another panel.
  static Future<void> show(
    BuildContext context, {
    String? currentPath,
    ValueChanged<KkfcNavDestination>? onDestinationSelected,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: KkfcOpacity.scrim),
      transitionDuration: KkfcMotion.durLayout,
      pageBuilder: (dialogContext, _, _) => Align(
        alignment: Alignment.centerLeft,
        child: KkfcNavigationDrawer._modalOverlay(
          currentPath: currentPath,
          onDestinationSelected: onDestinationSelected,
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        if (MediaQuery.disableAnimationsOf(context)) {
          return child;
        }
        final slide =
            Tween<Offset>(
              begin: const Offset(-1.0, 0.0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic,
              ),
            );
        return SlideTransition(position: slide, child: child);
      },
    );
  }

  String? _resolveCurrentPath(BuildContext context) {
    if (currentPath != null) return currentPath;
    final router = GoRouter.maybeOf(context);
    return router?.routeInformationProvider.value.uri.path;
  }

  String _workspaceScopeLabel(UserRole? role) {
    final canPos = role?.canAccessPos ?? true;
    final canKitchen = role?.canAccessKitchenBoard ?? false;
    if (canPos && canKitchen) return 'POS & Kitchen';
    if (canKitchen) return 'Kitchen Display';
    return 'Point of Sale';
  }

  void _closeDrawer(BuildContext context) {
    if (_isModalOverlay) {
      Navigator.of(context).pop();
      return;
    }
    final scaffold = Scaffold.maybeOf(context);
    if (scaffold?.isDrawerOpen ?? false) {
      scaffold!.closeDrawer();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _handleSelect(
    BuildContext context,
    WidgetRef ref,
    KkfcNavDestination destination,
    String? activePath,
  ) {
    HapticFeedback.selectionClick();
    if (onDestinationSelected != null) {
      _closeDrawer(context);
      onDestinationSelected!(destination);
      return;
    }
    if (destination.route == AppRoutes.orders) {
      ref.read(recentOrdersProvider.notifier).refresh();
    }
    if (activePath == destination.route) {
      _closeDrawer(context);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (_isModalOverlay) {
      Navigator.of(context).pop();
    } else if (router == null) {
      _closeDrawer(context);
    }
    router?.go(destination.route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    final sections = kkfcNavSectionsForRole(role);
    final activePath = _resolveCurrentPath(context);
    final roleTitle = role?.displayName ?? 'Cashier Staff';
    final roleSubtitle = _workspaceScopeLabel(role);
    final initial = roleTitle.isNotEmpty ? roleTitle[0].toUpperCase() : 'K';

    return Drawer(
      key: const ValueKey('kkfc-navigation-drawer'),
      width: drawerWidth,
      backgroundColor: KkfcColors.shell,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      elevation: 12,
      child: Stack(
        children: [
          // Subtle decorative copper arcs in the top-right corner
          const Positioned(
            top: 0,
            right: 0,
            width: 180.0,
            height: 110.0,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: HeaderWavesPainter(),
                  isComplex: true,
                  willChange: false,
                ),
              ),
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Brand + Close Burger Row
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20.0, 14.0, 12.0, 12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Image.asset(
                          'assets/images/logo_light.png',
                          height: 28.0,
                          fit: BoxFit.contain,
                          semanticLabel: 'KitchenFlow',
                          errorBuilder: (context, error, stackTrace) =>
                              const Text(
                                'KitchenFlow',
                                style: TextStyle(
                                  fontFamily: KkfcFonts.schibstedGrotesk,
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      IconButton(
                        key: const ValueKey('kkfc-nav-close-button'),
                        tooltip: 'Close navigation',
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          _closeDrawer(context);
                        },
                        style: IconButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(40.0, 40.0),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(
                          Icons.menu_rounded,
                          size: 22.0,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Role-filtered Navigation Sections
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 16.0),
                  children: [
                    for (var s = 0; s < sections.length; s++) ...[
                      if (s > 0) const SizedBox(height: 20.0),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          10.0,
                          6.0,
                          10.0,
                          8.0,
                        ),
                        child: Text(
                          sections[s].title,
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: 11.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            color: KkfcColors.shellMutedText,
                          ),
                        ),
                      ),
                      for (final destination in sections[s].destinations) ...[
                        _NavDrawerTile(
                          destination: destination,
                          isSelected: destination.matchesPath(activePath),
                          onTap: () => _handleSelect(
                            context,
                            ref,
                            destination,
                            activePath,
                          ),
                        ),
                        const SizedBox(height: 4.0),
                      ],
                    ],
                  ],
                ),
              ),

              // Footer: Copper Avatar + Role Profile
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.10),
                      width: 1.0,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: 8.0),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18.0, 14.0, 18.0, 4.0),
                    child: Row(
                      children: [
                        Container(
                          width: 38.0,
                          height: 38.0,
                          decoration: const BoxDecoration(
                            color: KkfcColors.action,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initial,
                            style: const TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontSize: 15.0,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12.0),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                roleTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: KkfcFonts.ibmPlexSans,
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 1.0),
                              Text(
                                roleSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: KkfcFonts.ibmPlexSans,
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w500,
                                  color: KkfcColors.shellMutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavDrawerTile extends StatelessWidget {
  const _NavDrawerTile({
    required this.destination,
    required this.isSelected,
    required this.onTap,
  });

  final KkfcNavDestination destination;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fgColor = isSelected ? KkfcColors.onShellSelected : Colors.white;
    final iconColor = isSelected
        ? KkfcColors.onShellSelected
        : Colors.white.withValues(alpha: 0.90);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('kkfc-nav-item-${destination.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(KkfcRadius.md),
        splashColor: Colors.white.withValues(alpha: 0.10),
        highlightColor: KkfcColors.shellRaised.withValues(alpha: 0.65),
        child: AnimatedContainer(
          duration: KkfcMotion.durMicro,
          curve: Curves.easeOutCubic,
          height: KkfcTargets.posMinimum,
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          decoration: BoxDecoration(
            color: isSelected ? KkfcColors.shellSelected : Colors.transparent,
            borderRadius: BorderRadius.circular(KkfcRadius.md),
          ),
          child: Row(
            children: [
              Icon(destination.icon, size: 20.0, color: iconColor),
              const SizedBox(width: 12.0),
              Expanded(
                child: Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: 14.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
