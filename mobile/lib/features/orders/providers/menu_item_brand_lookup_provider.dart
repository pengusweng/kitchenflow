import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/new_order/data/repositories/brand_repository.dart';
import 'package:mobile/features/new_order/data/repositories/menu_repository.dart';
import 'package:mobile/features/new_order/data/seed/sample_brands.dart';
import 'package:mobile/features/new_order/data/seed/sample_menu.dart';
import 'package:mobile/features/orders/data/models/recent_order_item.dart';

final _uuidRegex = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Resolved lookup tables for matching an order's line items to their [AssignedBrand].
@immutable
class MenuItemBrandLookup {
  const MenuItemBrandLookup({
    this.byMenuItemId = const {},
    this.byBrandId = const {},
    this.byNormalizedItemName = const {},
  });

  static const empty = MenuItemBrandLookup();

  final Map<String, AssignedBrand> byMenuItemId;
  final Map<String, AssignedBrand> byBrandId;
  final Map<String, AssignedBrand> byNormalizedItemName;

  /// Resolves the brand for a [RecentOrderItem], preferring explicit brand
  /// metadata on the item itself, then `menuItemId` lookup, then normalized
  /// item-name lookup (for offline/sample orders).
  AssignedBrand? resolve(RecentOrderItem item) {
    final explicitName = item.brandName?.trim();
    final explicitCode = item.brandCode?.trim();
    final explicitId = item.brandId?.trim();

    if (explicitName != null && explicitName.isNotEmpty) {
      return AssignedBrand(
        id: explicitId ?? '',
        code: explicitCode ?? '',
        name: explicitName,
      );
    }

    if (explicitId != null && explicitId.isNotEmpty) {
      final matched = byBrandId[explicitId];
      if (matched != null) return matched;
    }

    if (item.menuItemId.isNotEmpty) {
      final matched = byMenuItemId[item.menuItemId];
      if (matched != null) return matched;
    }

    final normalizedName = _normalizeName(item.name);
    if (normalizedName.isNotEmpty) {
      return byNormalizedItemName[normalizedName];
    }

    return null;
  }

  static String _normalizeName(String raw) => raw.trim().toLowerCase();
}

/// Fetches and caches the `menu_item_id -> AssignedBrand` map across all brands
/// for the active session so Recent Orders can group multi-brand items cleanly
/// without extra backend changes.
final menuItemBrandLookupProvider = FutureProvider<MenuItemBrandLookup>((
  ref,
) async {
  // Re-evaluate when the signed-in session changes; skip network calls when signed out.
  final token = ref.watch(sessionTokenProvider);
  if (token == null || token.isEmpty) {
    return MenuItemBrandLookup.empty;
  }

  List<AssignedBrand> brands;
  try {
    final fetched = await ref.read(brandRepositoryProvider).getAll();
    brands = fetched.isNotEmpty ? fetched : sampleAssignedBrands;
  } catch (_) {
    brands = sampleAssignedBrands;
  }
  final menuRepo = ref.read(menuRepositoryProvider);

  final byMenuItemId = <String, AssignedBrand>{};
  final byBrandId = <String, AssignedBrand>{};
  final byNormalizedItemName = <String, AssignedBrand>{};

  await Future.wait(
    brands.map((brand) async {
      byBrandId[brand.id] = brand;
      try {
        final items = _uuidRegex.hasMatch(brand.id)
            ? await menuRepo.getByBrand(brand.id)
            : sampleMenuForBrand(brand.code);
        for (final item in items) {
          if (item.id.isNotEmpty) {
            byMenuItemId[item.id] = brand;
          }
          final normalized = MenuItemBrandLookup._normalizeName(item.name);
          if (normalized.isNotEmpty) {
            byNormalizedItemName.putIfAbsent(normalized, () => brand);
          }
        }
      } catch (_) {
        // Ignore per-brand failures (e.g. 403 for restricted staff or offline)
        // so other brands still resolve cleanly.
      }
    }),
  );

  return MenuItemBrandLookup(
    byMenuItemId: Map.unmodifiable(byMenuItemId),
    byBrandId: Map.unmodifiable(byBrandId),
    byNormalizedItemName: Map.unmodifiable(byNormalizedItemName),
  );
});
