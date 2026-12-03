import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Use this instead of Scaffold on every screen.
/// Content draws edge to edge, and SafeArea keeps it clear of system bars.
class KkfcScaffold extends StatelessWidget {
  const KkfcScaffold({
    super.key,
    this.scaffoldKey,
    this.appBar,
    required this.body,
    this.bottomBar,
    this.drawer,
    this.backgroundColor,
    this.topSafeArea,
    this.bottomSafeArea,
    this.statusBarIconBrightness,
  });

  final GlobalKey<ScaffoldState>? scaffoldKey;
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomBar;
  final Widget? drawer;
  final Color? backgroundColor;
  final bool? topSafeArea;
  final bool? bottomSafeArea;
  final Brightness? statusBarIconBrightness;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultIconBrightness = isDark ? Brightness.light : Brightness.dark;
    final effectiveStatusBarIcons =
        statusBarIconBrightness ?? defaultIconBrightness;
    final effectiveStatusBarBrightness =
        effectiveStatusBarIcons == Brightness.light
        ? Brightness.dark
        : Brightness.light;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: effectiveStatusBarIcons,
        statusBarBrightness: effectiveStatusBarBrightness,
        systemNavigationBarIconBrightness: defaultIconBrightness,
      ),
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: backgroundColor,
        appBar: appBar,
        drawer: drawer,
        // The AppBar already clears the status bar, so pad the top only when there isn't one.
        body: SafeArea(
          top: topSafeArea ?? (appBar == null),
          bottom: bottomSafeArea ?? (bottomBar == null),
          child: body,
        ),
        bottomNavigationBar: bottomBar == null
            ? null
            : SafeArea(top: false, child: bottomBar!),
      ),
    );
  }
}
