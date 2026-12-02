import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

/// Metadata card for [RecentOrderDetailPane], rendering operational status,
/// order channel, confirmation timestamp, notes, and cancellation reason.
class RecentOrderMetadataCard extends StatelessWidget {
  const RecentOrderMetadataCard({super.key, required this.order});

  final RecentOrder order;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(KkfcSpace.s16),
      decoration: BoxDecoration(
        color: KkfcColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(KkfcRadius.md),
        border: Border.all(color: KkfcColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Left: Status & Payment Badge
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.schedule_outlined,
                      size: 16.0,
                      color: KkfcColors.ink3,
                    ),
                    const SizedBox(width: KkfcSpace.s8),
                    Flexible(
                      child: Text(
                        order.statusLabel,
                        style: const TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: KkfcTextSizes.textSm,
                          fontWeight: FontWeight.w500,
                          color: KkfcColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: KkfcSpace.s8),
                    _buildPaymentBadge(order),
                  ],
                ),
              ),

              const SizedBox(width: KkfcSpace.s16),

              // Right: Channel
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.storefront_outlined,
                      size: 16.0,
                      color: KkfcColors.ink3,
                    ),
                    const SizedBox(width: KkfcSpace.s8),
                    Expanded(
                      child: Text(
                        'Channel: ${order.channel}',
                        style: const TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: KkfcTextSizes.textSm,
                          fontWeight: FontWeight.w500,
                          color: KkfcColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (order.effectiveLastActionAt != null) ...[
            const SizedBox(height: KkfcSpace.s12),
            Row(
              children: [
                const Icon(
                  Icons.update_outlined,
                  size: 16.0,
                  color: KkfcColors.ink3,
                ),
                const SizedBox(width: KkfcSpace.s8),
                Expanded(
                  child: Text(
                    '${order.lastActionPrefix} ${formatConfirmedAt(order.effectiveLastActionAt!)}',
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
                      fontWeight: FontWeight.w500,
                      color: KkfcColors.ink2,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (order.notes != null && order.notes!.isNotEmpty) ...[
            const SizedBox(height: KkfcSpace.s12),
            Text(
              'Notes: ${order.notes}',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textSm,
                fontWeight: FontWeight.w500,
                color: KkfcColors.ink2,
              ),
            ),
          ],
          if (order.cancellationReason != null &&
              order.cancellationReason!.isNotEmpty) ...[
            const SizedBox(height: KkfcSpace.s12),
            Text(
              'Cancellation Reason: ${order.cancellationReason}',
              style: const TextStyle(
                fontFamily: KkfcFonts.ibmPlexSans,
                fontSize: KkfcTextSizes.textSm,
                fontWeight: FontWeight.w500,
                color: Color(0xFFB3261E),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentBadge(RecentOrder order) {
    final Color bgColor;
    final Color borderColor;
    final Color textColor;
    final String label;

    if (order.isRefunded) {
      bgColor = KkfcColors.neutralBg;
      borderColor = KkfcColors.neutralBorder;
      textColor = KkfcColors.neutral;
      label = 'Refunded';
    } else if (order.isPaid) {
      bgColor = KkfcColors.successBg;
      borderColor = KkfcColors.successBorder;
      textColor = KkfcColors.success;
      label = 'Paid';
    } else {
      bgColor = KkfcColors.warningBg;
      borderColor = KkfcColors.warningBorder;
      textColor = KkfcColors.warning;
      label = 'Unpaid';
    }

    return Container(
      key: ValueKey('detail-payment-badge-${label.toLowerCase()}'),
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(KkfcRadius.pill),
        border: Border.all(color: borderColor, width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.0,
            height: 6.0,
            decoration: BoxDecoration(color: textColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4.0),
          Text(
            label,
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: 11.0,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
