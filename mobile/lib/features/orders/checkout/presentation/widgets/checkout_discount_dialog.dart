import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/shared/widgets/kkfc_text_field.dart';

typedef ApplyDiscountCallback =
    Future<String?> Function({
      required CheckoutDiscountType discountType,
      required String idNumber,
      required String holderName,
    });

/// Modal dialog presenting available statutory discount options (Senior Citizen,
/// PWD), collecting the required ID number and holder name, and submitting to
/// `POST /orders/:orderId/discount`.
class CheckoutDiscountDialog extends StatefulWidget {
  const CheckoutDiscountDialog({
    super.key,
    required this.subtotalCentavos,
    required this.onApply,
  });

  final int subtotalCentavos;
  final ApplyDiscountCallback onApply;

  static Future<bool?> show(
    BuildContext context, {
    required int subtotalCentavos,
    required ApplyDiscountCallback onApply,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => CheckoutDiscountDialog(
        subtotalCentavos: subtotalCentavos,
        onApply: onApply,
      ),
    );
  }

  @override
  State<CheckoutDiscountDialog> createState() => _CheckoutDiscountDialogState();
}

class _CheckoutDiscountDialogState extends State<CheckoutDiscountDialog> {
  CheckoutDiscountType? _selectedType;
  late final TextEditingController _idNumberController;
  late final TextEditingController _holderNameController;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _idNumberController = TextEditingController();
    _holderNameController = TextEditingController();
  }

  @override
  void dispose() {
    _idNumberController.dispose();
    _holderNameController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_isSubmitting &&
      _selectedType != null &&
      _idNumberController.text.trim().isNotEmpty &&
      _holderNameController.text.trim().isNotEmpty;

  Future<void> _handleSubmit() async {
    final type = _selectedType;
    if (type == null || !_canSubmit) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final error = await widget.onApply(
      discountType: type,
      idNumber: _idNumberController.text.trim(),
      holderName: _holderNameController.text.trim(),
    );

    if (!mounted) return;

    if (error != null) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = error;
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final preview = calculateStatutoryDiscount(widget.subtotalCentavos);
    final selectedType = _selectedType;

    return Dialog(
      key: const ValueKey('checkout-discount-dialog'),
      backgroundColor: KkfcColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KkfcRadius.lg),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480.0),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(KkfcSpace.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 36.0,
                    height: 36.0,
                    decoration: BoxDecoration(
                      color: KkfcColors.actionTint,
                      borderRadius: BorderRadius.circular(KkfcRadius.sm),
                    ),
                    child: const Icon(
                      Icons.local_offer_outlined,
                      color: KkfcColors.action,
                      size: 20.0,
                    ),
                  ),
                  const SizedBox(width: KkfcSpace.s12),
                  const Expanded(
                    child: Text(
                      'Select Discount',
                      style: TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textLg,
                        fontWeight: FontWeight.w700,
                        color: KkfcColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('checkout-discount-close-button'),
                    tooltip: 'Close',
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, color: KkfcColors.ink3),
                  ),
                ],
              ),
              const SizedBox(height: KkfcSpace.s16),

              // Available Discount Option Cards
              for (final type in CheckoutDiscountType.values) ...[
                _buildOptionCard(
                  type: type,
                  isSelected: selectedType == type,
                  previewTotalCentavos: preview.totalCentavos,
                ),
                const SizedBox(height: KkfcSpace.s8),
              ],

              // Required ID & Holder Name fields once an option is chosen
              if (selectedType != null) ...[
                const SizedBox(height: KkfcSpace.s12),
                Container(
                  padding: const EdgeInsets.all(KkfcSpace.s12),
                  decoration: BoxDecoration(
                    color: KkfcColors.successBg,
                    borderRadius: BorderRadius.circular(KkfcRadius.sm),
                    border: Border.all(color: KkfcColors.successBorder),
                  ),
                  child: Column(
                    children: [
                      _buildPreviewRow(
                        'VAT Exempt (12%)',
                        '-${formatPeso(preview.vatExemptCentavos)}',
                      ),
                      const SizedBox(height: KkfcSpace.s4),
                      _buildPreviewRow(
                        '${selectedType.label} Discount (20%)',
                        '-${formatPeso(preview.discountCentavos)}',
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: KkfcSpace.s8),
                        child: Divider(
                          height: 1.0,
                          color: KkfcColors.successBorder,
                        ),
                      ),
                      _buildPreviewRow(
                        'New Total',
                        formatPeso(preview.totalCentavos),
                        isBold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: KkfcSpace.s16),
                KkfcTextField.standard(
                  key: const ValueKey('checkout-discount-id-input'),
                  label: 'ID Number',
                  controller: _idNumberController,
                  hint: selectedType.idHint,
                  enabled: !_isSubmitting,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [LengthLimitingTextInputFormatter(64)],
                  onChanged: (_) => setState(() => _errorMessage = null),
                ),
                const SizedBox(height: KkfcSpace.s12),
                KkfcTextField.standard(
                  key: const ValueKey('checkout-discount-holder-input'),
                  label: 'Holder Name',
                  controller: _holderNameController,
                  hint: 'e.g. Juan Dela Cruz',
                  enabled: !_isSubmitting,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [LengthLimitingTextInputFormatter(255)],
                  onChanged: (_) => setState(() => _errorMessage = null),
                  onSubmitted: (_) => _handleSubmit(),
                ),
              ],

              // Inline error banner
              if (_errorMessage != null) ...[
                const SizedBox(height: KkfcSpace.s12),
                Container(
                  key: const ValueKey('checkout-discount-error-banner'),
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
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: KkfcColors.danger,
                        size: 18.0,
                      ),
                      const SizedBox(width: KkfcSpace.s8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textSm,
                            fontWeight: FontWeight.w600,
                            color: KkfcColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: KkfcSpace.s20),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: const ValueKey('checkout-discount-cancel-button'),
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: KkfcSpace.s8),
                  ElevatedButton(
                    key: const ValueKey('checkout-discount-apply-button'),
                    onPressed: _canSubmit ? _handleSubmit : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KkfcColors.action,
                      disabledBackgroundColor: KkfcColors.border,
                      foregroundColor: Colors.white,
                      disabledForegroundColor: KkfcColors.ink3,
                      padding: const EdgeInsets.symmetric(
                        horizontal: KkfcSpace.s20,
                        vertical: KkfcSpace.s12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(KkfcRadius.md),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18.0,
                            height: 18.0,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.0,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Apply Discount',
                            style: TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionCard({
    required CheckoutDiscountType type,
    required bool isSelected,
    required int previewTotalCentavos,
  }) {
    final icon = type == CheckoutDiscountType.seniorCitizen
        ? Icons.elderly_outlined
        : Icons.accessible_outlined;

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: isSelected ? KkfcColors.actionTint : KkfcColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(KkfcRadius.md),
          border: Border.all(
            color: isSelected ? KkfcColors.action : KkfcColors.border,
            width: isSelected ? 2.0 : 1.0,
          ),
        ),
        child: InkWell(
          key: ValueKey('checkout-discount-option-${type.apiValue.toLowerCase()}'),
          onTap: _isSubmitting
              ? null
              : () {
                  setState(() {
                    _selectedType = type;
                    _errorMessage = null;
                  });
                },
          borderRadius: BorderRadius.circular(KkfcRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KkfcSpace.s16,
              vertical: KkfcSpace.s12,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: isSelected ? KkfcColors.action : KkfcColors.ink2,
                  size: 22.0,
                ),
                const SizedBox(width: KkfcSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        type.label,
                        style: TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: KkfcTextSizes.textBase,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? KkfcColors.actionInk : KkfcColors.ink,
                        ),
                      ),
                      Text(
                        type.subtitle,
                        style: const TextStyle(
                          fontFamily: KkfcFonts.ibmPlexSans,
                          fontSize: KkfcTextSizes.textXs,
                          color: KkfcColors.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatPeso(previewTotalCentavos),
                  style: const TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textSm,
                    fontWeight: FontWeight.w700,
                    color: KkfcColors.success,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewRow(
    String label,
    String value, {
    bool isBold = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: KkfcTextSizes.textSm,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: KkfcColors.success,
            ),
          ),
        ),
        const SizedBox(width: KkfcSpace.s8),
        Text(
          value,
          style: TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: KkfcTextSizes.textSm,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            color: KkfcColors.success,
          ),
        ),
      ],
    );
  }
}
