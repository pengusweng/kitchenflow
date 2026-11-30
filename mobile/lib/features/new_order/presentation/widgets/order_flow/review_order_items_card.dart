import 'package:flutter/material.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_brand_group.dart';

class ReviewOrderItemsCard extends StatelessWidget {
  const ReviewOrderItemsCard({
    super.key,
    required this.brandGroups,
    required this.channel,
    required this.lineCount,
    required this.itemCount,
    required this.total,
  });

  final List<ReviewBrandGroup> brandGroups;
  final MenuChannel channel;
  final int lineCount;
  final int itemCount;
  final int total;

  static String formatModifiers(CartLine line, [String? brandName]) {
    final parts = <String>[];
    for (final g in line.item.modifierGroups) {
      final selId = line.selections[g.id] ?? g.defaultOptionId;
      if (g.isAddOn && selId != ModifierGroup.addOnOn) continue;

      final opt = g.optionById(selId);
      if (opt.priceDeltaCentavos != 0) {
        final delta = opt.priceDeltaCentavos;
        final sign = delta > 0 ? '+' : '';
        final str = (delta % 100 == 0)
            ? '₱${delta ~/ 100}'
            : formatPeso(delta.abs());
        parts.add('${opt.label} ($sign$str)');
      } else {
        parts.add(opt.label);
      }
    }

    final mods = parts.join(', ');
    if (brandName != null && brandName.isNotEmpty) {
      return mods.isNotEmpty ? '$brandName · $mods' : brandName;
    }
    return mods;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(
          color: const Color(0xFFDDD6C9),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: "1 line · 2 items"
          Text(
            '$lineCount line${lineCount == 1 ? '' : 's'} · $itemCount item${itemCount == 1 ? '' : 's'}',
            style: const TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 16.0,
              fontWeight: FontWeight.w700,
              color: Color(0xFF19293E),
            ),
          ),
          const SizedBox(height: 14),

          // Order Lines Grouped by Brand
          for (final (gIdx, group) in brandGroups.indexed) ...[
            if (gIdx > 0) ...[
              const SizedBox(height: 16),
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0xFFEDE8DF),
              ),
              const SizedBox(height: 14),
            ],

            // Brand Section Header Label
            Container(
              key: ValueKey(
                'review-brand-group-${group.brand.code.toLowerCase()}',
              ),
              margin: const EdgeInsets.only(bottom: 12.0),
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
                vertical: 7.0,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F6F2),
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(
                  color: const Color(0xFFE2DDD5),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: [
                  // Brand Code Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6.0,
                      vertical: 2.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4.0),
                      border: Border.all(
                        color: const Color(0xFFC7BFAF),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      group.brand.code.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: 11.0,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF19293E),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),

                  // Brand Name & Item Count
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            group.brand.name,
                            style: const TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontSize: 14.0,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF19293E),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6.0),
                        Text(
                          '(${group.totalQuantity} item${group.totalQuantity == 1 ? '' : 's'})',
                          style: const TextStyle(
                            fontFamily: KkfcFonts.text,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF586579),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Brand Subtotal
                  Text(
                    formatPeso(group.totalCentavos(channel)),
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF19293E),
                    ),
                  ),
                ],
              ),
            ),

            // Items under this brand
            for (final (i, line) in group.lines.indexed) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12.0),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF2ECE1),
                  ),
                ),
              Row(
                key: ValueKey('review-order-line-${line.id}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Quantity: "2×"
                  Text(
                    '${line.quantity}×',
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 15.0,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF19293E),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Name & Modifiers
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.item.name,
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: 15.0,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF19293E),
                            height: 1.25,
                          ),
                        ),
                        if (formatModifiers(line).isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            formatModifiers(line),
                            style: const TextStyle(
                              fontFamily: KkfcFonts.text,
                              fontSize: 13.0,
                              color: Color(0xFF586579),
                              height: 1.35,
                            ),
                          ),
                        ],
                        if (line.kitchenNote != null &&
                            line.kitchenNote!.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Note: ${line.kitchenNote}',
                            style: const TextStyle(
                              fontFamily: KkfcFonts.text,
                              fontSize: 12.5,
                              fontStyle: FontStyle.italic,
                              color: Color(0xFF76849A),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Line Total
                  Text(
                    formatPeso(line.totalCentavos(channel)),
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 15.0,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF19293E),
                    ),
                  ),
                ],
              ),
            ],
          ],

          const SizedBox(height: 18),
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFEDE8DF),
          ),
          const SizedBox(height: 14),

          // Subtotal Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Subtotal',
                style: TextStyle(
                  fontFamily: KkfcFonts.text,
                  fontSize: 15.0,
                  color: Color(0xFF586579),
                ),
              ),
              Text(
                formatPeso(total),
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 15.0,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF19293E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Total Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total',
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 18.0,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF19293E),
                ),
              ),
              Text(
                formatPeso(total),
                style: const TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: 18.0,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF19293E),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
