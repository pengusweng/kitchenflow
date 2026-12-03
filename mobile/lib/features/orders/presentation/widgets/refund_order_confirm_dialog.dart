import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

/// Confirmation popup presented before recording a full refund for a paid order.
///
/// Collects a mandatory refund reason (up to 1000 characters) and calls
/// [onConfirm]. If [onConfirm] returns `null`, the refund succeeded and the
/// dialog closes with `true`. If [onConfirm] returns an error message, the
/// dialog stays open and renders it inline.
class RefundOrderConfirmDialog extends StatefulWidget {
  const RefundOrderConfirmDialog({
    super.key,
    required this.order,
    required this.onConfirm,
    this.onCancel,
  });

  final RecentOrder order;
  final Future<String?> Function(String reason) onConfirm;
  final VoidCallback? onCancel;

  static const double maxDialogWidth = 480.0;
  static const int maxReasonLength = 1000;

  @override
  State<RefundOrderConfirmDialog> createState() =>
      _RefundOrderConfirmDialogState();
}

class _RefundOrderConfirmDialogState extends State<RefundOrderConfirmDialog> {
  late final TextEditingController _reasonController;
  bool _showReasonError = false;
  bool _isSubmitting = false;
  String? _apiErrorMessage;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _handleReasonChanged(String value) {
    final trimmed = value.trim();
    if (_showReasonError &&
        trimmed.isNotEmpty &&
        trimmed.length <= RefundOrderConfirmDialog.maxReasonLength) {
      setState(() {
        _showReasonError = false;
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _handleConfirm() async {
    if (_isSubmitting) return;
    final trimmed = _reasonController.text.trim();
    if (trimmed.isEmpty ||
        trimmed.length > RefundOrderConfirmDialog.maxReasonLength) {
      setState(() {
        _showReasonError = true;
      });
      return;
    }

    setState(() {
      _showReasonError = false;
      _apiErrorMessage = null;
      _isSubmitting = true;
    });

    final error = await widget.onConfirm(trimmed);
    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSubmitting = false;
        _apiErrorMessage = error;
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
    final currentLength = _reasonController.text.length;
    final formattedTotal = formatPeso(ord.totalCentavos);

    return PopScope(
      canPop: !_isSubmitting,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: reduceMotion ? 1.0 : 0.96, end: 1.0),
        duration: reduceMotion ? Duration.zero : KkfcMotion.durOverlay,
        curve: KkfcMotion.easeSpring,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Dialog(
          key: const ValueKey('refund-order-confirm-dialog'),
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
              maxWidth: RefundOrderConfirmDialog.maxDialogWidth,
            ),
            child: SingleChildScrollView(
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
                          Icons.undo_rounded,
                          size: 20.0,
                          color: KkfcColors.danger,
                        ),
                      ),
                      const SizedBox(width: KkfcSpace.s12),
                      Expanded(
                        child: Text(
                          'Refund Order ${ord.orderCode}?',
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textXl,
                            fontWeight: KkfcFontWeights.bold,
                            color: KkfcColors.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('refund-order-close-button'),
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

                  const SizedBox(height: KkfcSpace.s12),

                  Text(
                    'This will record a full refund of $formattedTotal for this order. This action cannot be undone.',
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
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
                                '${ord.ticketNumber} · ${ord.statusLabel}',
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
                          formattedTotal,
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

                  const SizedBox(height: KkfcSpace.s16),

                  // Reason field
                  const Text(
                    'Reason for refund',
                    style: TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
                      fontWeight: KkfcFontWeights.bold,
                      color: KkfcColors.ink,
                    ),
                  ),
                  const SizedBox(height: KkfcSpace.s8),
                  TextField(
                    key: const ValueKey('refund-order-reason-field'),
                    controller: _reasonController,
                    enabled: !_isSubmitting,
                    minLines: 3,
                    maxLines: 4,
                    maxLength: RefundOrderConfirmDialog.maxReasonLength,
                    onChanged: _handleReasonChanged,
                    buildCounter: (
                      context, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => null,
                    style: const TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: KkfcTextSizes.textSm,
                      color: KkfcColors.ink,
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: KkfcColors.surface,
                      hintText: 'For example: wrong order served',
                      hintStyle: const TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textSm,
                        color: KkfcColors.ink3,
                      ),
                      contentPadding: const EdgeInsets.all(KkfcSpace.s12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(KkfcRadius.sm),
                        borderSide: BorderSide(
                          color: _showReasonError
                              ? KkfcColors.danger
                              : KkfcColors.border,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(KkfcRadius.sm),
                        borderSide: BorderSide(
                          color: _showReasonError
                              ? KkfcColors.danger
                              : KkfcColors.border,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(KkfcRadius.sm),
                        borderSide: BorderSide(
                          color: _showReasonError
                              ? KkfcColors.danger
                              : KkfcColors.focus,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: KkfcSpace.s4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_showReasonError)
                        const Expanded(
                          child: Text(
                            'Enter a reason for refund.',
                            key: ValueKey('refund-order-reason-error'),
                            style: TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontSize: KkfcTextSizes.textXs,
                              fontWeight: KkfcFontWeights.medium,
                              color: KkfcColors.danger,
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      Text(
                        '$currentLength/${RefundOrderConfirmDialog.maxReasonLength}',
                        style: const TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: KkfcTextSizes.textXs,
                          color: KkfcColors.ink3,
                        ),
                      ),
                    ],
                  ),

                  // Inline API Error Banner
                  if (_apiErrorMessage != null) ...[
                    const SizedBox(height: KkfcSpace.s12),
                    Container(
                      key: const ValueKey('refund-order-error-banner'),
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
                              _apiErrorMessage!,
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
                            key: const ValueKey('refund-order-cancel-button'),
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
                            key: const ValueKey('refund-order-confirm-button'),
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
                                    'Refund Payment',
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

/// Shows [RefundOrderConfirmDialog] and returns `true` if the payment was refunded.
Future<bool?> showRefundOrderConfirmDialog(
  BuildContext context, {
  required RecentOrder order,
  required Future<String?> Function(String reason) onConfirm,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: KkfcColors.ink.withValues(alpha: KkfcOpacity.scrim),
    builder: (dialogContext) {
      return RefundOrderConfirmDialog(
        order: order,
        onConfirm: onConfirm,
        onCancel: () => Navigator.of(dialogContext).pop(false),
      );
    },
  );
}
