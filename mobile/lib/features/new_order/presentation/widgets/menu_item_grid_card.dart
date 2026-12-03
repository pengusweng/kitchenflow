import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/presentation/widgets/item_customization_dialog.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_item_image.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';

/// An impeccable grid card for menu items containing strictly the item's
/// image, name, and price.
class MenuItemGridCard extends ConsumerStatefulWidget {
  const MenuItemGridCard({
    super.key,
    required this.item,
    required this.channel,
  });

  final MenuItem item;
  final MenuChannel channel;

  @override
  ConsumerState<MenuItemGridCard> createState() => _MenuItemGridCardState();
}

class _MenuItemGridCardState extends ConsumerState<MenuItemGridCard> {
  bool _cardPressed = false;

  Future<void> _onAdd(MenuItem item) async {
    HapticFeedback.lightImpact();

    final brand = ref.read(activeBrandProvider);
    await showItemCustomizationDialog(
      context,
      item: item,
      channel: widget.channel,
      brandName: brand.name,
    );

    if (mounted) {
      setState(() => _cardPressed = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final availability = item.availabilityFor(widget.channel);
    final orderable = availability == MenuAvailability.available;
    final price = formatPeso(item.priceFor(widget.channel));

    return Semantics(
      button: true,
      enabled: orderable,
      label: '${item.name}, $price',
      child: AnimatedScale(
        scale: _cardPressed && orderable ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('menu-grid-card-${item.id}'),
            borderRadius: BorderRadius.circular(KkfcRadius.sm),
            onTap: orderable ? () => _onAdd(item) : null,
            onTapDown: (_) {
              if (orderable) setState(() => _cardPressed = true);
            },
            onTapCancel: () {
              if (orderable) setState(() => _cardPressed = false);
            },
            onTapUp: (_) {
              if (orderable) setState(() => _cardPressed = false);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(KkfcRadius.sm),
                border: Border.all(
                  color: _cardPressed
                      ? const Color(0xFF76849A)
                      : const Color(0xFFDDD6C9),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: _cardPressed ? 0.08 : 0.035,
                    ),
                    blurRadius: _cardPressed ? 6 : 4,
                    offset: Offset(0, _cardPressed ? 2 : 1),
                  ),
                ],
              ),
              child: Opacity(
                opacity: orderable ? 1.0 : 0.70,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Menu item image fills top edge-to-edge of the card
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(KkfcRadius.sm - 1),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            MenuItemImage(imageUrl: item.imageUrl),
                            if (!orderable)
                              Container(
                                color: Colors.white.withValues(alpha: 0.65),
                                alignment: Alignment.center,
                                child: _GridAvailabilityBadge(
                                  widget.item.availabilityFor(widget.channel),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    // 2. Menu item name and price
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8.0, 6.0, 8.0, 8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF19293E),
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            price,
                            style: const TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF19293E),
                              fontFeatures: [FontFeature.tabularFigures()],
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
        ),
      ),
    );
  }
}

class _GridAvailabilityBadge extends StatelessWidget {
  const _GridAvailabilityBadge(this.availability);

  final MenuAvailability availability;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (availability) {
      MenuAvailability.stockout => (
        const Color(0xFFFEE4E2),
        const Color(0xFFB42318),
        'STOCKOUT',
      ),
      MenuAvailability.manualOff => (
        const Color(0xFFFEE4E2),
        const Color(0xFFB42318),
        'MANUAL OFF',
      ),
      MenuAvailability.inactive => (
        const Color(0xFFF2F4F7),
        const Color(0xFF475467),
        'INACTIVE',
      ),
      MenuAvailability.available => (
        Colors.transparent,
        Colors.transparent,
        '',
      ),
    };
    if (label.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 3.0),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: KkfcFonts.ibmPlexSans,
          fontSize: 10.0,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
