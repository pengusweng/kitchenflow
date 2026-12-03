import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';

/// Segmented view mode toggle with a spring-animated sliding pill indicator
/// allowing the cashier to switch seamlessly between Grid view and List view
/// for the menu catalog.
class CatalogViewModeToggle extends ConsumerWidget {
  const CatalogViewModeToggle({
    super.key,
    this.showLabels = false,
    this.expand = false,
  });

  /// When true, renders 'Grid' and 'List' text labels alongside the icons.
  final bool showLabels;

  /// When true, fills the available width with equal-width segments.
  final bool expand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewMode = ref.watch(menuViewModeProvider);
    final isGrid = viewMode == MenuViewMode.grid;

    Widget buildToggleBody(double? segmentWidth) {
      return Stack(
        children: [
          // Sliding active selection pill with soft spring motion
          AnimatedAlign(
            duration: KkfcMotion.durRelease,
            curve: KkfcMotion.easeSpring,
            alignment: isGrid ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              width: segmentWidth ?? 34.0,
              height: 34.0,
              decoration: BoxDecoration(
                color: KkfcColors.selected,
                borderRadius: BorderRadius.circular(KkfcRadius.sm - 2),
                boxShadow: KkfcElevation.shadow1,
              ),
            ),
          ),
          Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (expand)
                Expanded(
                  child: _ToggleSegment(
                    key: const ValueKey('menu-view-mode-grid'),
                    icon: Icons.grid_view_rounded,
                    label: showLabels ? 'Grid' : null,
                    isSelected: isGrid,
                    tooltip: 'Grid view',
                    expand: true,
                    onTap: () {
                      if (!isGrid) {
                        HapticFeedback.selectionClick();
                        ref
                            .read(menuViewModeProvider.notifier)
                            .set(MenuViewMode.grid);
                      }
                    },
                  ),
                )
              else
                _ToggleSegment(
                  key: const ValueKey('menu-view-mode-grid'),
                  icon: Icons.grid_view_rounded,
                  label: showLabels ? 'Grid' : null,
                  isSelected: isGrid,
                  tooltip: 'Grid view',
                  onTap: () {
                    if (!isGrid) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(menuViewModeProvider.notifier)
                          .set(MenuViewMode.grid);
                    }
                  },
                ),
              const SizedBox(width: 3.0),
              if (expand)
                Expanded(
                  child: _ToggleSegment(
                    key: const ValueKey('menu-view-mode-list'),
                    icon: Icons.view_list_rounded,
                    label: showLabels ? 'List' : null,
                    isSelected: !isGrid,
                    tooltip: 'List view',
                    expand: true,
                    onTap: () {
                      if (isGrid) {
                        HapticFeedback.selectionClick();
                        ref
                            .read(menuViewModeProvider.notifier)
                            .set(MenuViewMode.list);
                      }
                    },
                  ),
                )
              else
                _ToggleSegment(
                  key: const ValueKey('menu-view-mode-list'),
                  icon: Icons.view_list_rounded,
                  label: showLabels ? 'List' : null,
                  isSelected: !isGrid,
                  tooltip: 'List view',
                  onTap: () {
                    if (isGrid) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(menuViewModeProvider.notifier)
                          .set(MenuViewMode.list);
                    }
                  },
                ),
            ],
          ),
        ],
      );
    }

    return Container(
      height: 40.0,
      width: expand ? double.infinity : (showLabels ? null : 77.0),
      decoration: BoxDecoration(
        color: KkfcColors.canvasSunken,
        borderRadius: BorderRadius.circular(KkfcRadius.sm),
      ),
      padding: const EdgeInsets.all(3.0),
      child: expand
          ? LayoutBuilder(
              builder: (context, constraints) {
                final segWidth = ((constraints.maxWidth - 3.0) / 2.0).clamp(
                  0.0,
                  double.infinity,
                );
                return buildToggleBody(segWidth);
              },
            )
          : buildToggleBody(null),
    );
  }
}

class _ToggleSegment extends StatefulWidget {
  const _ToggleSegment({
    super.key,
    required this.icon,
    this.label,
    required this.isSelected,
    required this.tooltip,
    this.expand = false,
    required this.onTap,
  });

  final IconData icon;
  final String? label;
  final bool isSelected;
  final String tooltip;
  final bool expand;
  final VoidCallback onTap;

  @override
  State<_ToggleSegment> createState() => _ToggleSegmentState();
}

class _ToggleSegmentState extends State<_ToggleSegment> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.isSelected ? Colors.white : KkfcColors.ink3;
    final hasLabel = widget.label != null && widget.label!.isNotEmpty;

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? KkfcMotion.pressScale : 1.0,
            duration: _pressed ? KkfcMotion.durPress : KkfcMotion.durRelease,
            curve: _pressed ? KkfcMotion.easeOut : KkfcMotion.easeSpring,
            child: SizedBox(
              width: widget.expand ? double.infinity : (hasLabel ? null : 34.0),
              height: 34.0,
              child: Center(
                child: Padding(
                  padding: hasLabel
                      ? const EdgeInsets.symmetric(horizontal: 6.0)
                      : EdgeInsets.zero,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: KkfcMotion.durMicro,
                        child: Icon(
                          widget.icon,
                          key: ValueKey(
                            '${widget.icon.codePoint}-${widget.isSelected}',
                          ),
                          size: hasLabel ? 16.0 : 18.0,
                          color: fg,
                        ),
                      ),
                      if (hasLabel) ...[
                        const SizedBox(width: 5.0),
                        Flexible(
                          child: Text(
                            widget.label!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: fg,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
