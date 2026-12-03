import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/availability/data/models/availability_model.dart';
import 'package:mobile/features/new_order/presentation/widgets/channel_tabs.dart';
import 'package:mobile/shared/menu_channel_mapping.dart';
import 'package:mobile/shared/widgets/logout_button.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// The application top bar matching the KKFC POS design system.
///
/// Section title, role badge, and actions vary depending
/// on the logged-in user's role.
class AppHeader extends ConsumerWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    this.title = 'Orders',
    this.titleWidget,
    this.role,
    this.onRoleTap,
    this.leading,
    this.showNavigationButton,
    this.onNavigationTap,
    this.trailing,
    this.actions,
    this.height = KkfcSizing.appBar,
    this.topPadding = 0.0,
    this.contentScale = 1.0,
    this.padding,
    this.backgroundColor,
    this.showLogout = true,
    this.showWaveAccents = true,
    // Legacy MenuHeader compatibility properties
    this.compact,
    this.channel,
    this.onChannelChanged,
    this.staffName,
    this.staffRole,
  });

  /// The section or screen title (e.g. 'Orders'). Defaults to 'Orders'.
  final String? title;

  /// Custom title widget, overriding [title] if provided.
  final Widget? titleWidget;

  /// Role label shown in the role badge/pill (e.g. 'Cashier Staff').
  /// Defaults to 'Cashier Staff'.
  final String? role;

  /// Callback when the role pill is tapped.
  final VoidCallback? onRoleTap;

  /// Custom leading widget placed before the 'KKFC POS' text.
  final Widget? leading;

  /// Whether to show the burger navigation button on the left side of the
  /// header. Defaults to showing automatically when [leading] is null and
  /// either [onNavigationTap] is provided or the enclosing [Scaffold] has a
  /// drawer.
  final bool? showNavigationButton;

  /// Custom callback when the burger navigation button is tapped.
  /// Defaults to calling `Scaffold.maybeOf(context)?.openDrawer()`.
  final VoidCallback? onNavigationTap;

  /// Custom trailing widget. If provided, replaces the default role pill.
  final Widget? trailing;

  /// Additional action widgets placed before the trailing / role widget.
  final List<Widget>? actions;

  /// Total height of the app header bar (excluding [topPadding]).
  /// Defaults to [KkfcSizing.appBar] (56px).
  final double height;

  /// Optional top inset padding (e.g., status bar safe area) painted with the
  /// same header background and wave accents.
  final double topPadding;

  /// Optional uniform scale applied to the header row content (e.g., when
  /// compressing the header during scroll).
  final double contentScale;

  /// Inset padding for the header row. Defaults to 20px horizontal.
  final EdgeInsetsGeometry? padding;

  /// Background color of the header bar. Defaults to [KkfcColors.shell] (#19293E).
  final Color? backgroundColor;

  /// Whether to display the logout button on the right side of the header.
  final bool showLogout;

  /// Whether to display the subtle copper wave/arc accents on the navy shell header.
  final bool showWaveAccents;

  /// Legacy compatibility property from MenuHeader.
  final bool? compact;

  /// Legacy compatibility property from MenuHeader.
  final PosChannel? channel;

  /// Legacy compatibility property from MenuHeader.
  final ValueChanged<PosChannel>? onChannelChanged;

  /// Legacy compatibility property from MenuHeader.
  final String? staffName;

  /// Legacy compatibility property from MenuHeader.
  final String? staffRole;

  @override
  Size get preferredSize => Size.fromHeight(height + topPadding);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userRole = ref.watch(userRoleProvider);
    final fallbackRole = userRole?.displayName ?? 'Cashier Staff';
    final effectiveRole = staffRole ?? role ?? fallbackRole;
    final isCompact = compact ?? (MediaQuery.sizeOf(context).width < 600);
    final channelWidget = (channel != null && onChannelChanged != null)
        ? ChannelTabs(
            inverted: true,
            selected: menuChannelForPos(channel!),
            onSelected: (selected) =>
                onChannelChanged!(posChannelForMenu(selected)),
          )
        : null;

    final scaffoldState = Scaffold.maybeOf(context);
    final shouldShowNavButton =
        showNavigationButton ??
        (leading == null &&
            (onNavigationTap != null || (scaffoldState?.hasDrawer ?? false)));

    final Widget? effectiveLeading =
        leading ??
        (shouldShowNavButton
            ? IconButton(
                key: const ValueKey('app-header-nav-button'),
                tooltip: 'Open navigation',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  if (onNavigationTap != null) {
                    onNavigationTap!();
                  } else {
                    Scaffold.maybeOf(context)?.openDrawer();
                  }
                },
                constraints: BoxConstraints(
                  minWidth: isCompact ? 32.0 : 40.0,
                  minHeight: isCompact ? 32.0 : 40.0,
                ),
                padding: EdgeInsets.zero,
                visualDensity: isCompact ? VisualDensity.compact : null,
                style: IconButton.styleFrom(
                  foregroundColor: Colors.white,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: Size(
                    isCompact ? 32.0 : 40.0,
                    isCompact ? 32.0 : 40.0,
                  ),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(
                  Icons.menu_rounded,
                  color: Colors.white,
                  size: isCompact ? 20.0 : 22.0,
                ),
              )
            : null);

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isPhone = screenWidth < 600.0;
    final isVeryNarrow = screenWidth < 360.0;
    final showCenteredLogo = channelWidget == null;

    final logoImage = Image.asset(
      'assets/images/logo_light.png',
      height: isCompact ? 24.0 : 34.0,
      fit: BoxFit.contain,
      semanticLabel: 'KitchenFlow',
      errorBuilder: (context, error, stackTrace) => const Text(
        'KKFC POS',
        style: TextStyle(
          fontFamily: KkfcFonts.ibmPlexSans,
          fontSize: KkfcTextSizes.textXs,
          fontWeight: KkfcFontWeights.bold,
          letterSpacing: 1.0,
          color: KkfcColors.shellMutedText,
        ),
      ),
    );

    final logoWidget = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isCompact ? (isVeryNarrow ? 74.0 : 120.0) : 220.0,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: contentScale == 1.0
            ? logoImage
            : Transform.scale(
                scale: contentScale,
                alignment: Alignment.center,
                child: logoImage,
              ),
      ),
    );

    final leftSection = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (effectiveLeading != null) ...[
          effectiveLeading,
          SizedBox(
            width: isCompact
                ? (isVeryNarrow ? KkfcSpace.s4 : KkfcSpace.s8)
                : KkfcSpace.s12,
          ),
        ],
        if (!showCenteredLogo && !isCompact) ...[
          logoWidget,
          const SizedBox(width: KkfcSpace.s16),
        ],
        if (titleWidget != null) ...[
          Flexible(child: titleWidget!),
        ] else if (title != null && title!.isNotEmpty) ...[
          Flexible(
            child: isCompact
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title!,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: 16.0,
                        fontWeight: KkfcFontWeights.bold,
                        color: Colors.white,
                      ),
                    ),
                  )
                : Text(
                    title!,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textLg,
                      fontWeight: KkfcFontWeights.bold,
                      color: Colors.white,
                    ),
                  ),
          ),
        ],
      ],
    );

    final showRoleChip =
        trailing == null && !isPhone && effectiveRole.isNotEmpty;
    final hasRightContentBeforeLogout =
        (actions?.isNotEmpty ?? false) || trailing != null || showRoleChip;

    final rightSection = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...?actions,
        if (trailing != null)
          trailing!
        else if (showRoleChip)
          Flexible(
            child: AppHeaderRoleChip(
              role: effectiveRole,
              onTap: onRoleTap,
              compact: isCompact,
            ),
          ),
        if (showLogout) ...[
          if (hasRightContentBeforeLogout)
            SizedBox(
              width: isCompact
                  ? (isVeryNarrow ? KkfcSpace.s2 : KkfcSpace.s4)
                  : KkfcSpace.s8,
            ),
          LogoutButton(color: Colors.white, compact: isCompact),
        ],
      ],
    );

    final headerRow = Padding(
      padding:
          padding ??
          EdgeInsets.symmetric(
            horizontal: isCompact
                ? (isVeryNarrow ? KkfcSpace.s12 : KkfcSpace.s16)
                : KkfcSpace.s20,
          ),
      child: showCenteredLogo
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: leftSection,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact
                        ? (isVeryNarrow ? KkfcSpace.s4 : KkfcSpace.s12)
                        : KkfcSpace.s12,
                  ),
                  child: logoWidget,
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: rightSection,
                  ),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(flex: isCompact ? 2 : 1, child: leftSection),
                if (!isCompact) ...[
                  const SizedBox(width: KkfcSpace.s12),
                  Flexible(child: channelWidget),
                  const SizedBox(width: KkfcSpace.s12),
                ],
                Flexible(flex: isCompact ? 3 : 1, child: rightSection),
              ],
            ),
    );

    final Widget innerContent;
    if (isCompact && channelWidget != null) {
      innerContent = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: height, child: headerRow),
          Padding(
            padding: const EdgeInsets.only(
              left: KkfcSpace.s16,
              right: KkfcSpace.s16,
              bottom: KkfcSpace.s12,
            ),
            child: Center(child: channelWidget),
          ),
        ],
      );
    } else {
      innerContent = SizedBox(height: height, child: headerRow);
    }

    final Widget content = topPadding > 0.0
        ? Padding(
            padding: EdgeInsets.only(top: topPadding),
            child: innerContent,
          )
        : innerContent;

    final background = backgroundColor ?? KkfcColors.shell;
    final isNavy = background == KkfcColors.shell;

    Widget headerBody = content;
    if (showWaveAccents && isNavy) {
      headerBody = Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: isCompact ? 180.0 : 260.0,
            child: const IgnorePointer(
              child: CustomPaint(painter: HeaderWavesPainter()),
            ),
          ),
          content,
        ],
      );
    }

    return Material(color: background, child: headerBody);
  }
}

/// Role badge / pill displayed on the right side of [AppHeader].
class AppHeaderRoleChip extends StatelessWidget {
  const AppHeaderRoleChip({
    super.key,
    required this.role,
    this.onTap,
    this.compact,
  });

  final String role;
  final VoidCallback? onTap;
  final bool? compact;

  @override
  Widget build(BuildContext context) {
    final isCompact = compact ?? (MediaQuery.sizeOf(context).width < 600);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KkfcRadius.pill),
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 8 : 14,
            vertical: isCompact ? 4 : 7,
          ),
          decoration: BoxDecoration(
            color: KkfcColors.shellRoleBg,
            borderRadius: BorderRadius.circular(KkfcRadius.pill),
            border: Border.all(color: KkfcColors.shellRoleBorder, width: 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  role,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: isCompact
                        ? KkfcTextSizes.textXs
                        : KkfcTextSizes.textMd,
                    fontWeight: KkfcFontWeights.medium,
                    color: Colors.white,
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

/// Backward compatibility alias for [AppHeader].
typedef MenuHeader = AppHeader;
