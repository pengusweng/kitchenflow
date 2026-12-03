import 'package:flutter/material.dart';

/// Displays a menu item's network or asset image with a warm placeholder
/// fallback while loading, when missing, or when loading fails.
class MenuItemImage extends StatelessWidget {
  const MenuItemImage({
    super.key,
    required this.imageUrl,
    this.placeholderBadgeSize = 36.0,
    this.placeholderIconSize = 18.0,
  });

  final String? imageUrl;
  final double placeholderBadgeSize;
  final double placeholderIconSize;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final placeholder = _DishImagePlaceholder(
      badgeSize: placeholderBadgeSize,
      iconSize: placeholderIconSize,
    );

    if (url != null && url.isNotEmpty) {
      if (url.startsWith('http://') || url.startsWith('https://')) {
        return Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => placeholder,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return placeholder;
          },
        );
      }
      return Image.asset(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    return placeholder;
  }
}

class _DishImagePlaceholder extends StatelessWidget {
  const _DishImagePlaceholder({
    required this.badgeSize,
    required this.iconSize,
  });

  final double badgeSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF4EFE6),
      child: Center(
        child: Container(
          width: badgeSize,
          height: badgeSize,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Icon(
            Icons.restaurant_rounded,
            size: iconSize,
            color: const Color(0xFF8C7D6B),
          ),
        ),
      ),
    );
  }
}
