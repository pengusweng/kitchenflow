import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

/// Renders the list of line items with modifiers and notes for [RecentOrderDetailPane].
class RecentOrderItemsList extends StatelessWidget {
  const RecentOrderItemsList({super.key, required this.items});

  final List<RecentOrderItem> items;

  @override
  Widget build(BuildContext context) {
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

  Widget _buildItemRow(RecentOrderItem item) {
    final unitFormatted = formatPeso(item.unitPriceCentavos);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Name and Quantity x Price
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
            Text(
              '${item.quantity} × $unitFormatted',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textBase,
                fontWeight: FontWeight.w500,
                color: KkfcColors.ink,
              ),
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
