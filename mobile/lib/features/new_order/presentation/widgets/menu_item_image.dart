import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Whether the current platform supports `flutter_cache_manager`'s SQLite-backed
/// disk cache (`sqflite` is available on Android, iOS, and macOS; Web uses the
/// browser's built-in HTTP disk cache, and Windows/Linux do not bundle sqflite).
bool get menuItemDiskCacheSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

class _MenuImageCacheManager extends CacheManager with ImageCacheManager {
  _MenuImageCacheManager()
    : super(
        Config(
          MenuItemImageCache.cacheKey,
          stalePeriod: const Duration(days: 14),
          maxNrOfCacheObjects: 300,
        ),
      );
}

/// Shared disk cache manager for POS menu item photos on supported platforms.
///
/// Mixes in [ImageCacheManager] so `maxWidthDiskCache` resizing works cleanly
/// with `cached_network_image`. Menu photos rarely change during a shift, so
/// caching up to 300 images on disk for 14 days avoids re-downloading across
/// restarts and brand switches.
class MenuItemImageCache {
  MenuItemImageCache._();

  static const String cacheKey = 'kkfcMenuItemImages';
  static const int maxDiskImageWidth = 720;

  static final ImageCacheManager instance = _MenuImageCacheManager();
}

const Set<String> _signedQueryParamNames = {
  'token',
  'signature',
  'sig',
  'expires',
  'x-amz-signature',
  'x-amz-credential',
  'x-amz-security-token',
  'x-goog-signature',
  'x-goog-credential',
};

/// Derives a stable disk/memory cache key for a network image URL.
///
/// Static and versioned URLs (e.g. `?v=2`) keep their full URL so cache
/// busting works. Expiring signed URLs strip auth/expiry query parameters so
/// refreshed tokens still hit the existing cached file.
String menuImageCacheKey(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.queryParameters.isEmpty) {
    return url;
  }

  final hasSignedParam = uri.queryParameters.keys.any(
    (k) => _signedQueryParamNames.contains(k.toLowerCase()),
  );
  if (!hasSignedParam) {
    return url;
  }

  return Uri(
    scheme: uri.scheme,
    userInfo: uri.userInfo,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path,
  ).toString();
}

/// Quantizes a target physical pixel width into a small set of buckets so
/// cards with slightly different widths share the same decoded `ImageCache`
/// entry instead of fragmenting memory.
int bucketMenuImageWidth(double physicalWidth) {
  if (!physicalWidth.isFinite || physicalWidth <= 0) {
    return 512;
  }
  if (physicalWidth <= 256) return 256;
  if (physicalWidth <= 384) return 384;
  if (physicalWidth <= 512) return 512;
  return MenuItemImageCache.maxDiskImageWidth;
}

/// Builds the [ImageProvider] used by [MenuItemImage] and background prefetching
/// so prefetched images populate both the disk cache (where supported) and the
/// in-memory cache.
ImageProvider<Object> buildMenuItemImageProvider(
  String url, {
  int memCacheWidth = 512,
  BaseCacheManager? cacheManager,
}) {
  final ImageProvider<Object> provider =
      (cacheManager != null || menuItemDiskCacheSupported)
      ? CachedNetworkImageProvider(
          url,
          cacheKey: menuImageCacheKey(url),
          cacheManager: cacheManager ?? MenuItemImageCache.instance,
          maxWidth: MenuItemImageCache.maxDiskImageWidth,
        )
      : NetworkImage(url);
  return ResizeImage.resizeIfNeeded(memCacheWidth, null, provider);
}

/// Displays a menu item's network or asset image with disk + memory caching
/// (browser HTTP cache on Web), decoded resolution downscaling, and a warm
/// placeholder fallback while loading, when missing, or when loading fails.
class MenuItemImage extends StatelessWidget {
  const MenuItemImage({
    super.key,
    required this.imageUrl,
    this.placeholderBadgeSize = 36.0,
    this.placeholderIconSize = 18.0,
    this.targetLogicalWidth,
    this.cacheManager,
  });

  final String? imageUrl;
  final double placeholderBadgeSize;
  final double placeholderIconSize;

  /// Optional display width in logical pixels used to compute the decoded
  /// bitmap resolution. Defaults to 220 logical px (standard menu card width).
  final double? targetLogicalWidth;
  final BaseCacheManager? cacheManager;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final placeholder = _DishImagePlaceholder(
      badgeSize: placeholderBadgeSize,
      iconSize: placeholderIconSize,
    );

    if (url == null || url.isEmpty) {
      return placeholder;
    }

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final targetWidth = bucketMenuImageWidth(
      (targetLogicalWidth ?? 220.0) * dpr,
    );

    if (url.startsWith('http://') || url.startsWith('https://')) {
      if (cacheManager != null || menuItemDiskCacheSupported) {
        return CachedNetworkImage(
          imageUrl: url,
          cacheKey: menuImageCacheKey(url),
          cacheManager: cacheManager ?? MenuItemImageCache.instance,
          fit: BoxFit.cover,
          memCacheWidth: targetWidth,
          maxWidthDiskCache: MenuItemImageCache.maxDiskImageWidth,
          fadeInDuration: const Duration(milliseconds: 160),
          fadeOutDuration: const Duration(milliseconds: 100),
          useOldImageOnUrlChange: true,
          placeholder: (_, _) => placeholder,
          errorWidget: (_, failedUrl, error) {
            if (kDebugMode) {
              debugPrint('MenuItemImage failed to load $failedUrl: $error');
            }
            return placeholder;
          },
        );
      }

      return Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: targetWidth,
        gaplessPlayback: true,
        errorBuilder: (_, error, _) {
          if (kDebugMode) {
            debugPrint('MenuItemImage failed to load $url: $error');
          }
          return placeholder;
        },
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return placeholder;
        },
      );
    }

    return Image.asset(
      url,
      fit: BoxFit.cover,
      cacheWidth: targetWidth,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => placeholder,
    );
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
