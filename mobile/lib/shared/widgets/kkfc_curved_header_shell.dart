import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/shared/widgets/app_header.dart';

/// Shared metrics for the collapsible curved-sheet KKFC header.
abstract final class KkfcCurvedHeaderMetrics {
  static const double wideBreakpoint = 850.0;
  static const double collapseDistance = 84.0;
  static const double mobileExpandedHeight = 72.0;
  static const double mobileCollapsedHeight = 44.0;
  static const double wideExpandedHeight = 76.0;
  static const double wideCollapsedHeight = 48.0;
  static const double collapsedScale = 0.94;
  static const double sheetExpandedRadius = 24.0;
  static const double sheetCollapsedRadius = 14.0;
}

/// Controller tracking scroll-driven header compression (`0.0` = expanded,
/// `1.0` = fully squished).
class KkfcHeaderCollapseController extends ValueNotifier<double> {
  KkfcHeaderCollapseController() : super(0.0);

  void updateFromMetrics(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    final next = (metrics.pixels / KkfcCurvedHeaderMetrics.collapseDistance)
        .clamp(0.0, 1.0);
    if ((next - value).abs() > 0.002) {
      value = next;
    }
  }

  bool handleScroll(ScrollNotification notification) {
    if (notification.depth == 0) {
      updateFromMetrics(notification.metrics);
    }
    return false;
  }

  bool handleMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0) {
      updateFromMetrics(notification.metrics);
    }
    return false;
  }

  void reset() {
    if (value != 0.0) {
      value = 0.0;
    }
  }
}

/// Shared shell pairing the collapsible navy [AppHeader] (with centered
/// KitchenFlow logo and left burger navigation button) with a rounded-top
/// content sheet that smoothly squishes as the user scrolls down.
class KkfcCurvedHeaderShell extends StatefulWidget {
  const KkfcCurvedHeaderShell({
    super.key,
    required this.body,
    this.title = 'Orders',
    this.titleWidget,
    this.role,
    this.onRoleTap,
    this.leading,
    this.showNavigationButton,
    this.onNavigationTap,
    this.trailing,
    this.actions,
    this.showLogout = true,
    this.compact,
    this.controller,
    this.listenToBodyScroll = true,
    this.headerWrapper,
    this.sheetKey,
  });

  /// Main screen content rendered inside the rounded-top curved sheet.
  final Widget body;

  /// Screen title passed to [AppHeader].
  final String? title;

  /// Optional custom title widget passed to [AppHeader].
  final Widget? titleWidget;

  /// Optional role override passed to [AppHeader].
  final String? role;

  /// Optional callback when the role chip is tapped.
  final VoidCallback? onRoleTap;

  /// Optional custom leading widget passed to [AppHeader].
  final Widget? leading;

  /// Whether to show the burger navigation button on the left of [AppHeader].
  final bool? showNavigationButton;

  /// Optional custom callback when the burger navigation button is tapped.
  final VoidCallback? onNavigationTap;

  /// Optional custom trailing widget passed to [AppHeader].
  final Widget? trailing;

  /// Optional additional action widgets passed to [AppHeader].
  final List<Widget>? actions;

  /// Whether to show the logout button in [AppHeader].
  final bool showLogout;

  /// Optional compact layout override passed to [AppHeader].
  final bool? compact;

  /// Optional external collapse controller (for screens that want to reset
  /// compression on step change or bind to a specific inner scrollable).
  final KkfcHeaderCollapseController? controller;

  /// Whether to automatically listen to vertical scroll notifications from
  /// [body]. Set to `false` when driving [controller] from a specific inner
  /// scrollable instead.
  final bool listenToBodyScroll;

  /// Optional wrapper around the built [AppHeader] (e.g., for entrance
  /// `SlideTransition` / `FadeTransition`).
  final Widget Function(BuildContext context, Widget header)? headerWrapper;

  /// Optional key attached to the curved sheet [ClipRRect].
  final Key? sheetKey;

  @override
  State<KkfcCurvedHeaderShell> createState() => _KkfcCurvedHeaderShellState();
}

class _KkfcCurvedHeaderShellState extends State<KkfcCurvedHeaderShell> {
  KkfcHeaderCollapseController? _internalController;

  KkfcHeaderCollapseController get _effectiveController =>
      widget.controller ?? (_internalController ??= KkfcHeaderCollapseController());

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= KkfcCurvedHeaderMetrics.wideBreakpoint;
    final topInset = MediaQuery.paddingOf(context).top;
    final isCompact = widget.compact ?? !isWide;

    final expandedHeaderHeight = isWide
        ? KkfcCurvedHeaderMetrics.wideExpandedHeight
        : KkfcCurvedHeaderMetrics.mobileExpandedHeight;
    final collapsedHeaderHeight = isWide
        ? KkfcCurvedHeaderMetrics.wideCollapsedHeight
        : KkfcCurvedHeaderMetrics.mobileCollapsedHeight;

    final controller = _effectiveController;

    Widget header = ValueListenableBuilder<double>(
      valueListenable: controller,
      builder: (context, t, _) {
        final currentHeight = lerpDouble(
          expandedHeaderHeight,
          collapsedHeaderHeight,
          t,
        )!;
        final contentScale = lerpDouble(
          1.0,
          KkfcCurvedHeaderMetrics.collapsedScale,
          t,
        )!;
        return AppHeader(
          title: widget.title,
          titleWidget: widget.titleWidget,
          role: widget.role,
          onRoleTap: widget.onRoleTap,
          leading: widget.leading,
          showNavigationButton: widget.showNavigationButton,
          onNavigationTap: widget.onNavigationTap,
          trailing: widget.trailing,
          actions: widget.actions,
          showLogout: widget.showLogout,
          compact: isCompact,
          height: currentHeight,
          topPadding: topInset,
          contentScale: contentScale,
        );
      },
    );

    if (widget.headerWrapper != null) {
      header = widget.headerWrapper!(context, header);
    }

    Widget sheetChild = widget.body;
    if (widget.listenToBodyScroll) {
      sheetChild = NotificationListener<ScrollNotification>(
        onNotification: controller.handleScroll,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: controller.handleMetrics,
          child: sheetChild,
        ),
      );
    }

    return ColoredBox(
      color: KkfcColors.shell,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child: ValueListenableBuilder<double>(
              valueListenable: controller,
              builder: (context, t, child) {
                final sheetRadius = lerpDouble(
                  KkfcCurvedHeaderMetrics.sheetExpandedRadius,
                  KkfcCurvedHeaderMetrics.sheetCollapsedRadius,
                  t,
                )!;
                return ClipRRect(
                  key: widget.sheetKey ?? const ValueKey('kkfc-curved-sheet'),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(sheetRadius),
                  ),
                  child: child,
                );
              },
              child: sheetChild,
            ),
          ),
        ],
      ),
    );
  }
}
