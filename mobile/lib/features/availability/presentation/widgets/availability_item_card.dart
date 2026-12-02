import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/availability/data/repositories/menu_item_availability_repository.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/shared/widgets/toast/kkfc_toaster.dart';

/// Item card for an individual menu item in the kitchen availability screen.
///
/// Displays:
/// - Menu item name
/// - Category · Brand
/// - Animated availability status (Available / Unavailable / Out of stock)
/// - Tactile animated toggle button ('Mark unavailable' / 'Mark available')
///   that updates availability directly without a confirmation dialog.
class AvailabilityItemCard extends ConsumerStatefulWidget {
  const AvailabilityItemCard({
    super.key,
    required this.item,
    required this.brandName,
    required this.channel,
    this.onUpdateAvailability,
    this.onAvailabilityChanged,
  });

  final MenuItem item;
  final String brandName;
  final MenuChannel channel;
  final Future<void> Function(bool availability)? onUpdateAvailability;
  final VoidCallback? onAvailabilityChanged;

  static String _labelForAvailability(MenuAvailability availability) =>
      switch (availability) {
        MenuAvailability.available => 'Available',
        MenuAvailability.stockout => 'Out of stock',
        MenuAvailability.manualOff => 'Unavailable',
        MenuAvailability.inactive => 'Inactive',
      };

  @override
  ConsumerState<AvailabilityItemCard> createState() =>
      _AvailabilityItemCardState();
}

class _AvailabilityItemCardState extends ConsumerState<AvailabilityItemCard> {
  bool _isUpdating = false;
  bool _isPressed = false;
  MenuAvailability? _optimisticAvailability;

  @override
  void didUpdateWidget(covariant AvailabilityItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.channel != widget.channel ||
        oldWidget.item.availabilityFor(oldWidget.channel) !=
            widget.item.availabilityFor(widget.channel)) {
      _optimisticAvailability = null;
    }
  }

  Future<void> _toggleAvailability(bool isAvailable) async {
    if (_isUpdating) return;

    HapticFeedback.lightImpact();
    final target = !isAvailable;
    setState(() {
      _isUpdating = true;
      _isPressed = false;
    });

    try {
      if (widget.onUpdateAvailability != null) {
        await widget.onUpdateAvailability!(target);
      } else {
        await ref
            .read(menuItemAvailabilityRepositoryProvider)
            .updateAvailability(
              menuItemId: widget.item.id,
              availability: target,
            );
      }

      if (!mounted) return;
      setState(() {
        _optimisticAvailability = target
            ? MenuAvailability.available
            : MenuAvailability.manualOff;
      });

      ref.invalidate(menuItemsProvider);
      ref.invalidate(visibleMenuItemsProvider);
      widget.onAvailabilityChanged?.call();

      KkfcToaster.success(
        context,
        message:
            '${widget.item.name} marked as ${target ? "available" : "unavailable"}',
      );
    } catch (_) {
      if (!mounted) return;
      KkfcToaster.error(
        context,
        message: 'Failed to update availability for ${widget.item.name}',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pressDuration = reduceMotion ? Duration.zero : KkfcMotion.durPress;
    final microDuration = reduceMotion ? Duration.zero : KkfcMotion.durMicro;
    final releaseDuration = reduceMotion
        ? Duration.zero
        : KkfcMotion.durRelease;
    final exitDuration = reduceMotion ? Duration.zero : KkfcMotion.durExit;

    final item = widget.item;
    final availability =
        _optimisticAvailability ?? item.availabilityFor(widget.channel);
    final statusLabel = AvailabilityItemCard._labelForAvailability(
      availability,
    );
    final isAvailable = availability == MenuAvailability.available;
    final actionLabel = isAvailable ? 'Mark unavailable' : 'Mark available';
    final categoryText = (item.category != null && item.category!.isNotEmpty)
        ? item.category!
        : 'Rice bowl';

    final buttonBg = isAvailable ? KkfcColors.surface : KkfcColors.successBg;
    final buttonBorder = isAvailable
        ? KkfcColors.borderStrong
        : KkfcColors.successBorder;
    final buttonFg = isAvailable ? KkfcColors.ink : KkfcColors.success;

    return AnimatedContainer(
      key: ValueKey('availability-item-card-${item.id}'),
      duration: microDuration,
      curve: KkfcMotion.easeOut,
      margin: const EdgeInsets.only(bottom: KkfcSpace.s12),
      padding: const EdgeInsets.all(KkfcSpace.s16),
      decoration: BoxDecoration(
        color: isAvailable ? KkfcColors.surface : KkfcColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(KkfcRadius.md),
        border: Border.all(
          color: KkfcColors.border,
          width: KkfcBorderWidth.thin,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Item Name
                Text(
                  item.name,
                  style: const TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: 16.0,
                    fontWeight: FontWeight.w700,
                    color: KkfcColors.ink,
                  ),
                ),
                const SizedBox(height: KkfcSpace.s4),

                // Category · Brand
                Text(
                  '$categoryText · ${widget.brandName}',
                  style: const TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: KkfcColors.ink3,
                  ),
                ),
                const SizedBox(height: KkfcSpace.s8),

                // Animated Availability Status Row
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: microDuration,
                      curve: KkfcMotion.easeOut,
                      width: 8.0,
                      height: 8.0,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isAvailable
                            ? KkfcColors.successSolid
                            : KkfcColors.availabilityUnavailableText,
                      ),
                    ),
                    const SizedBox(width: KkfcSpace.s8),
                    AnimatedSwitcher(
                      duration: releaseDuration,
                      reverseDuration: exitDuration,
                      switchInCurve: KkfcMotion.easeOut,
                      switchOutCurve: KkfcMotion.easeIn,
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previousChildren, ?currentChild],
                      ),
                      transitionBuilder: (child, animation) {
                        final slide = Tween<Offset>(
                          begin: const Offset(0.0, 0.28),
                          end: Offset.zero,
                        ).animate(animation);
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(position: slide, child: child),
                        );
                      },
                      child: Text(
                        statusLabel,
                        key: ValueKey('status-${item.id}-$statusLabel'),
                        style: TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: isAvailable
                              ? KkfcColors.ink
                              : KkfcColors.availabilityUnavailableText,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: KkfcSpace.s12),

          // Tactile Animated Toggle Button (Mark unavailable / Mark available)
          AnimatedScale(
            scale: _isPressed ? KkfcMotion.pressScale : 1.0,
            duration: _isPressed ? pressDuration : releaseDuration,
            curve: _isPressed ? KkfcMotion.easeOut : KkfcMotion.easeSpring,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('availability-change-button-${item.id}'),
                borderRadius: BorderRadius.circular(8.0),
                onTap: _isUpdating
                    ? null
                    : () => _toggleAvailability(isAvailable),
                onTapDown: _isUpdating
                    ? null
                    : (_) => setState(() => _isPressed = true),
                onTapCancel: () {
                  if (_isPressed) setState(() => _isPressed = false);
                },
                onTapUp: (_) {
                  if (_isPressed) setState(() => _isPressed = false);
                },
                child: AnimatedContainer(
                  duration: releaseDuration,
                  curve: KkfcMotion.easeOut,
                  constraints: const BoxConstraints(
                    minWidth: 146.0,
                    minHeight: 40.0,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14.0,
                    vertical: 9.0,
                  ),
                  decoration: BoxDecoration(
                    color: buttonBg,
                    borderRadius: BorderRadius.circular(8.0),
                    border: Border.all(
                      color: buttonBorder,
                      width: KkfcBorderWidth.thin,
                    ),
                  ),
                  child: AnimatedSize(
                    duration: releaseDuration,
                    curve: KkfcMotion.easeSpring,
                    child: Center(
                      widthFactor: 1.0,
                      child: AnimatedSwitcher(
                        duration: releaseDuration,
                        reverseDuration: exitDuration,
                        switchInCurve: KkfcMotion.easeSpring,
                        switchOutCurve: KkfcMotion.easeIn,
                        transitionBuilder: (child, animation) {
                          final slide = Tween<Offset>(
                            begin: const Offset(0.0, 0.22),
                            end: Offset.zero,
                          ).animate(animation);
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: slide,
                              child: child,
                            ),
                          );
                        },
                        child: _isUpdating
                            ? SizedBox(
                                key: const ValueKey('updating'),
                                width: 16.0,
                                height: 16.0,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.0,
                                  color: buttonFg,
                                ),
                              )
                            : Row(
                                key: ValueKey(
                                  'label-${item.id}-$isAvailable',
                                ),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isAvailable
                                        ? Icons.block_rounded
                                        : Icons.check_circle_outline_rounded,
                                    size: 16.0,
                                    color: buttonFg,
                                  ),
                                  const SizedBox(width: 6.0),
                                  Text(
                                    actionLabel,
                                    style: TextStyle(
                                      fontFamily: KkfcFonts.ibmPlexSans,
                                      fontSize: 14.0,
                                      fontWeight: FontWeight.w700,
                                      color: buttonFg,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
