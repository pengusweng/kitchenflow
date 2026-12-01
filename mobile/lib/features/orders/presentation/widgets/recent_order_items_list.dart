import 'package:flutter/material.dart';
import 'package:mobile/app/theme/brand_colors.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/providers/menu_item_brand_lookup_provider.dart';

/// Preferred brand ordering matching the KKFC design hierarchy.
const _preferredBrandOrder = ['GC', 'AI', 'KK'];

/// Renders the list of line items with modifiers and notes for [RecentOrderDetailPane],
/// grouped under brand section headers when brand metadata is available.
class RecentOrderItemsList extends StatelessWidget {
  const RecentOrderItemsList({
    super.key,
    required this.items,
    this.brandLookup = MenuItemBrandLookup.empty,
    this.fallbackBrandName,
  });

  final List<RecentOrderItem> items;
  final MenuItemBrandLookup brandLookup;
  final String? fallbackBrandName;

  @override
  Widget build(BuildContext context) {
    final groups = _groupByBrand();
    final hasAnyResolvedBrand = groups.any((g) => g.brand != null);

    // If no brand could be resolved for any item (e.g. bare fixture data),
    // render a flat list without a noisy "Other Items" header.
    if (!hasAnyResolvedBrand) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: KkfcSpace.s16),
            _buildItemRow(items[i]),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var g = 0; g < groups.length; g++) ...[
          if (g > 0) const SizedBox(height: KkfcSpace.s20),
          _buildBrandSection(groups[g]),
        ],
      ],
    );
  }

  List<_BrandItemGroup> _groupByBrand() {
    final fallbackName = fallbackBrandName?.trim();
    final fallbackBrand = (fallbackName != null && fallbackName.isNotEmpty)
        ? AssignedBrand(
            id: '',
            code: KkfcBrand.tryFrom(null, fallbackName)?.code ?? '',
            name: fallbackName,
          )
        : null;

    final grouped = <String, _BrandItemGroup>{};

    for (final item in items) {
      final resolved = brandLookup.resolve(item) ?? fallbackBrand;
      final groupKey = resolved != null
          ? (resolved.code.isNotEmpty
              ? resolved.code.toUpperCase()
              : resolved.name.toLowerCase())
          : '__other__';

      final existing = grouped[groupKey];
      if (existing != null) {
        existing.items.add(item);
      } else {
        grouped[groupKey] = _BrandItemGroup(
          key: groupKey,
          brand: resolved,
          items: [item],
        );
      }
    }

    final result = grouped.values.toList();
    result.sort((a, b) {
      if (a.brand == null && b.brand == null) return 0;
      if (a.brand == null) return 1;
      if (b.brand == null) return -1;

      final codeA = a.brand!.code.toUpperCase();
      final codeB = b.brand!.code.toUpperCase();
      final idxA = _preferredBrandOrder.indexOf(codeA);
      final idxB = _preferredBrandOrder.indexOf(codeB);
      if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
      if (idxA != -1) return -1;
      if (idxB != -1) return 1;
      return a.brand!.name.compareTo(b.brand!.name);
    });

    return result;
  }

  Widget _buildBrandSection(_BrandItemGroup group) {
    final brand = group.brand;
    final label = brand?.name ?? 'Other Items';
    final accent = brand != null
        ? KkfcBrand.colorFor(brand.code, brand.name)
        : KkfcColors.ink3;
    final tint = brand != null
        ? KkfcBrand.tintFor(brand.code, brand.name)
        : KkfcColors.surfaceSubtle;
    final logoAsset =
        brand != null ? KkfcBrand.logoFor(brand.code, brand.name) : null;
    final itemCount = group.items.fold<int>(0, (sum, i) => sum + i.quantity);
    final sectionTotalCentavos = group.items.fold<int>(
      0,
      (sum, i) => sum + i.totalCentavos,
    );

    return Column(
      key: ValueKey('recent-order-brand-group-${group.key}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Brand Header Pill
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: KkfcSpace.s12,
            vertical: KkfcSpace.s8,
          ),
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(KkfcRadius.sm),
            border: Border(
              left: BorderSide(color: accent, width: 3.0),
            ),
          ),
          child: Row(
            children: [
              if (logoAsset != null) ...[
                Image.asset(
                  logoAsset,
                  height: 18.0,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                const SizedBox(width: KkfcSpace.s8),
              ],
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textSm,
                    fontWeight: FontWeight.w700,
                    color: accent,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Text(
                '$itemCount ${itemCount == 1 ? 'item' : 'items'} · ${formatPeso(sectionTotalCentavos)}',
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textXs,
                  fontWeight: FontWeight.w600,
                  color: KkfcColors.ink2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: KkfcSpace.s12),

        // Items under this brand
        Padding(
          padding: const EdgeInsets.only(left: KkfcSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < group.items.length; i++) ...[
                if (i > 0) const SizedBox(height: KkfcSpace.s16),
                _buildItemRow(group.items[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildItemRow(RecentOrderItem item) {
    final unitFormatted = formatPeso(item.unitPriceCentavos);
    final lineTotalFormatted = formatPeso(item.totalCentavos);
    final hasModifierPrice = item.modifierPriceCentavos > 0;
    final breakdownText = hasModifierPrice
        ? '${item.quantity} × $unitFormatted (+${formatPeso(item.modifierPriceCentavos)} add-ons)'
        : '${item.quantity} × $unitFormatted';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Name, unit/modifier pricing breakdown, and line total
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                item.name,
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textBase,
                  fontWeight: FontWeight.w600,
                  color: KkfcColors.ink,
                ),
              ),
            ),
            const SizedBox(width: KkfcSpace.s12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  lineTotalFormatted,
                  style: const TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textBase,
                    fontWeight: FontWeight.w700,
                    color: KkfcColors.ink,
                  ),
                ),
                const SizedBox(height: KkfcSpace.s2),
                Text(
                  breakdownText,
                  style: const TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textXs,
                    fontWeight: FontWeight.w500,
                    color: KkfcColors.ink3,
                  ),
                ),
              ],
            ),
          ],
        ),

        // Modifiers (e.g. - Medium, - Sweet Potato Fries)
        for (final mod in item.modifiers) ...[
          const SizedBox(height: KkfcSpace.s2),
          Padding(
            padding: const EdgeInsets.only(left: KkfcSpace.s12),
            child: Text(
              '- $mod',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textSm,
                color: KkfcColors.ink2,
              ),
            ),
          ),
        ],

        // Notes / Instructions (e.g. * No Lettuce, * Plus Tomato)
        for (final note in item.notes) ...[
          const SizedBox(height: KkfcSpace.s2),
          Padding(
            padding: const EdgeInsets.only(left: KkfcSpace.s12),
            child: Text(
              '* $note',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textSm,
                fontWeight: FontWeight.w500,
                color: KkfcColors.ink2,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _BrandItemGroup {
  _BrandItemGroup({
    required this.key,
    required this.brand,
    required this.items,
  });

  final String key;
  final AssignedBrand? brand;
  final List<RecentOrderItem> items;
}
