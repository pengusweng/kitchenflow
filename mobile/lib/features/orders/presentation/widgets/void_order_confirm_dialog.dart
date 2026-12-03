import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

/// Confirmation popup presented before voiding an unpaid open order.
///
/// Calls [onConfirm] when the user confirms. If [onConfirm] returns `null`,
/// the void succeeded and the dialog closes with `true`. If [onConfirm]
/// returns an error message, the dialog stays open and displays it inline.
class VoidOrderConfirmDialog extends StatefulWidget {
  const VoidOrderConfirmDialog({
    super.key,
    required this.order,
    required this.onConfirm,
    this.onCancel,
    this.description,
  });

  final RecentOrder order;
  final Future<String?> Function() onConfirm;
  final VoidCallback? onCancel;
  final String? description;

  static const double maxDialogWidth = 440.0;

  @override
  State<VoidOrderConfirmDialog> createState() => _VoidOrderConfirmDialogState();
}

class _VoidOrderConfirmDialogState extends State<VoidOrderConfirmDialog> {
  bool _isSubmitting = false;
  String? _errorMessage;

  Future<void> _handleConfirm() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final error = await widget.onConfirm();
    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = error;
      });
    }
  }

  void _handleDismiss() {
    if (_isSubmitting) return;
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ord = widget.order;

    return PopScope(
      canPop: !_isSubmitting,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: reduceMotion ? 1.0 : 0.96, end: 1.0),
        duration: reduceMotion ? Duration.zero : KkfcMotion.durOverlay,
        curve: KkfcMotion.easeSpring,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Dialog(
          key: const ValueKey('void-order-confirm-dialog'),
          backgroundColor: KkfcColors.surface,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: KkfcSpace.s24,
            vertical: KkfcSpace.s24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KkfcRadius.lg),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: VoidOrderConfirmDialog.maxDialogWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.all(KkfcSpace.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 36.0,
                        height: 36.0,
                        decoration: BoxDecoration(
                          color: KkfcColors.dangerBg,
                          borderRadius: BorderRadius.circular(KkfcRadius.sm),
                          border: Border.all(color: KkfcColors.dangerBorder),
                        ),
                        child: const Icon(
                          Icons.block_outlined,
                          size: 20.0,
                          color: KkfcColors.danger,
                        ),
                      ),
                      const SizedBox(width: KkfcSpace.s12),
                      Expanded(
                        child: Text(
                          'Void Order ${ord.orderCode}?',
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textXl,
                            fontWeight: KkfcFontWeights.bold,
                            color: KkfcColors.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('void-order-close-button'),
                        onPressed: _isSubmitting ? null : _handleDismiss,
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20.0,
                          color: KkfcColors.ink2,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        splashRadius: 18.0,
                      ),
                    ],
                  ),

                  const SizedBox(height: KkfcSpace.s16),

                  // Description
                  Text(
                    widget.description ??
                        'This will permanently void this order and remove its kitchen ticket from the queue. This action cannot be undone.',
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
                      fontWeight: KkfcFontWeights.regular,
                      color: KkfcColors.ink2,
                      height: 1.45,
                    ),
                  ),

                  const SizedBox(height: KkfcSpace.s16),

                  // Order Summary Box
                  Container(
                    padding: const EdgeInsets.all(KkfcSpace.s12),
                    decoration: BoxDecoration(
                      color: KkfcColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(KkfcRadius.md),
                      border: Border.all(color: KkfcColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ord.ticketNumber,
                                style: const TextStyle(
                                  fontFamily: KkfcFonts.ibmPlexSans,
                                  fontSize: KkfcTextSizes.textXs,
                                  fontWeight: KkfcFontWeights.medium,
                                  color: KkfcColors.ink3,
                                ),
                              ),
                              const SizedBox(height: KkfcSpace.s2),
                              Text(
                                '${ord.channel} · ${ord.tableOrPickup}',
                                style: const TextStyle(
                                  fontFamily: KkfcFonts.ibmPlexSans,
                                  fontSize: KkfcTextSizes.textSm,
                                  fontWeight: KkfcFontWeights.semiBold,
                                  color: KkfcColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: KkfcSpace.s12),
                        Text(
                          formatPeso(ord.totalCentavos),
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textBase,
                            fontWeight: KkfcFontWeights.bold,
                            color: KkfcColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Inline Error Banner
                  if (_errorMessage != null) ...[
                    const SizedBox(height: KkfcSpace.s12),
                    Container(
                      key: const ValueKey('void-order-error-banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: KkfcSpace.s12,
                        vertical: KkfcSpace.s8,
                      ),
                      decoration: BoxDecoration(
                        color: KkfcColors.dangerBg,
                        borderRadius: BorderRadius.circular(KkfcRadius.sm),
                        border: Border.all(color: KkfcColors.dangerBorder),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1.0),
                            child: Icon(
                              Icons.error_outline,
                              size: 16.0,
                              color: KkfcColors.danger,
                            ),
                          ),
                          const SizedBox(width: KkfcSpace.s8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                fontFamily: KkfcFonts.ibmPlexSans,
                                fontSize: KkfcTextSizes.textXs,
                                fontWeight: KkfcFontWeights.medium,
                                color: KkfcColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: KkfcSpace.s24),

                  // Actions
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: KkfcSizing.controlMd,
                          child: OutlinedButton(
                            key: const ValueKey('void-order-cancel-button'),
                            onPressed: _isSubmitting ? null : _handleDismiss,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: KkfcColors.surface,
                              foregroundColor: KkfcColors.ink,
                              side: const BorderSide(
                                color: KkfcColors.border,
                                width: KkfcBorderWidth.thin,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  KkfcRadius.sm,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontFamily: KkfcFonts.ibmPlexSans,
                                fontSize: KkfcTextSizes.textBase,
                                fontWeight: KkfcFontWeights.semiBold,
                                color: KkfcColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: KkfcSpace.s12),
                      Expanded(
                        child: SizedBox(
                          height: KkfcSizing.controlMd,
                          child: FilledButton(
                            key: const ValueKey('void-order-confirm-button'),
                            onPressed: _isSubmitting ? null : _handleConfirm,
                            style: FilledButton.styleFrom(
                              backgroundColor: KkfcColors.danger,
                              foregroundColor: KkfcColors.onSolid,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  KkfcRadius.sm,
                                ),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 20.0,
                                    height: 20.0,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.0,
                                      color: KkfcColors.onSolid,
                                    ),
                                  )
                                : const Text(
                                    'Void Order',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: KkfcFonts.ibmPlexSans,
                                      fontSize: KkfcTextSizes.textBase,
                                      fontWeight: KkfcFontWeights.bold,
                                      color: KkfcColors.onSolid,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows [VoidOrderConfirmDialog] and returns `true` if the order was voided.
Future<bool?> showVoidOrderConfirmDialog(
  BuildContext context, {
  required RecentOrder order,
  required Future<String?> Function() onConfirm,
  String? description,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: KkfcColors.ink.withValues(alpha: KkfcOpacity.scrim),
    builder: (dialogContext) {
      return VoidOrderConfirmDialog(
        order: order,
        onConfirm: onConfirm,
        description: description,
        onCancel: () => Navigator.of(dialogContext).pop(false),
      );
    },
  );
}
