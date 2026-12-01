import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/pwd_id_formatter.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/senior_citizen_id_formatter.dart';
import 'package:mobile/features/orders/checkout/providers/checkout_provider.dart';
import 'package:mobile/shared/widgets/kkfc_text_field.dart';

typedef ApplyDiscountCallback = Future<String?> Function({
  required CheckoutDiscountType discountType,
  required String idNumber,
  required String holderName,
});

typedef RemoveDiscountCallback = Future<String?> Function();

/// Modal dialog presenting available statutory discount options (Senior Citizen,
/// PWD), collecting the required ID number and holder name, and submitting to
/// `POST /orders/:orderId/discount` (or removing/changing an existing discount).
class CheckoutDiscountDialog extends StatefulWidget {
  const CheckoutDiscountDialog({
    super.key,
    required this.subtotalCentavos,
    required this.onApply,
    this.onRemove,
    this.hasExistingDiscount = false,
    this.initialDiscountType,
    this.initialIdNumber,
    this.initialHolderName,
  });

  final int subtotalCentavos;
  final ApplyDiscountCallback onApply;
  final RemoveDiscountCallback? onRemove;
  final bool hasExistingDiscount;
  final CheckoutDiscountType? initialDiscountType;
  final String? initialIdNumber;
  final String? initialHolderName;

  static Future<bool?> show(
    BuildContext context, {
    required int subtotalCentavos,
    required ApplyDiscountCallback onApply,
    RemoveDiscountCallback? onRemove,
    bool hasExistingDiscount = false,
    CheckoutDiscountType? initialDiscountType,
    String? initialIdNumber,
    String? initialHolderName,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: KkfcElevation.shadowColor.withValues(
        alpha: KkfcOpacity.scrim,
      ),
      transitionDuration: reduceMotion ? Duration.zero : KkfcMotion.durOverlay,
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return CheckoutDiscountDialog(
          subtotalCentavos: subtotalCentavos,
          onApply: onApply,
          onRemove: onRemove,
          hasExistingDiscount: hasExistingDiscount,
          initialDiscountType: initialDiscountType,
          initialIdNumber: initialIdNumber,
          initialHolderName: initialHolderName,
        );
      },
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        if (reduceMotion || MediaQuery.disableAnimationsOf(dialogContext)) {
          return child;
        }

        final isReversing = animation.status == AnimationStatus.reverse;
        final scaleCurve = CurvedAnimation(
          parent: animation,
          curve: KkfcMotion.easeSpring,
          reverseCurve: Curves.easeInCubic,
        );
        final slideCurve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        final fadeCurve = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
          reverseCurve: const Interval(0.15, 1.0, curve: Curves.easeIn),
        );

        return FadeTransition(
          opacity: fadeCurve,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0.0, isReversing ? 0.025 : 0.045),
              end: Offset.zero,
            ).animate(slideCurve),
            child: ScaleTransition(
              scale: Tween<double>(
                begin: isReversing ? 0.96 : 0.94,
                end: 1.0,
              ).animate(scaleCurve),
              child: child,
            ),
          ),
        );
      },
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
    _selectedType = widget.initialDiscountType;
    _idNumberController = TextEditingController(
      text: widget.initialIdNumber ?? '',
    );
    _holderNameController = TextEditingController(
      text: widget.initialHolderName ?? '',
    );
  }

  @override
  void dispose() {
    _idNumberController.dispose();
    _holderNameController.dispose();
    super.dispose();
  }

  bool get _isPwd => _selectedType == CheckoutDiscountType.pwd;
  bool get _isSeniorCitizen =>
      _selectedType == CheckoutDiscountType.seniorCitizen;

  String? get _idValidationError {
    final value = _idNumberController.text.trim();
    if (value.isEmpty) return null;
    if (_isPwd && !isValidPwdIdNumber(value)) {
      return 'Format: RR-PPMM-BBB-NNNNNNN (5–7 trailing digits)';
    }
    if (_isSeniorCitizen && !isValidSeniorCitizenIdNumber(value)) {
      return 'Format: OSCA-YYYY-NNNNNN (5–7 trailing digits)';
    }
    return null;
  }

  bool get _canSubmit {
    if (_isSubmitting || _selectedType == null) return false;
    final id = _idNumberController.text.trim();
    final holder = _holderNameController.text.trim();
    if (id.isEmpty || holder.isEmpty) return false;
    if (_isPwd && !isValidPwdIdNumber(id)) return false;
    if (_isSeniorCitizen && !isValidSeniorCitizenIdNumber(id)) return false;
    return true;
  }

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

  Future<void> _handleRemove() async {
    final onRemove = widget.onRemove;
    if (onRemove == null || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final error = await onRemove();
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final preview = calculateStatutoryDiscount(widget.subtotalCentavos);
    final selectedType = _selectedType;

    return Dialog(
      key: const ValueKey('checkout-discount-dialog'),
      backgroundColor: KkfcColors.surface,
      elevation: 0.0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KkfcRadius.lg),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: KkfcColors.surface,
          borderRadius: BorderRadius.circular(KkfcRadius.lg),
          boxShadow: KkfcElevation.shadow3,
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
                    Expanded(
                      child: Text(
                        widget.hasExistingDiscount
                            ? 'Change or Remove Discount'
                            : 'Select Discount',
                        style: const TextStyle(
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
                    reduceMotion: reduceMotion,
                  ),
                  const SizedBox(height: KkfcSpace.s8),
                ],

                // Remove Discount button directly below the discount options
                if (widget.hasExistingDiscount && widget.onRemove != null) ...[
                  OutlinedButton.icon(
                    key: const ValueKey('checkout-discount-remove-button'),
                    onPressed: _isSubmitting ? null : _handleRemove,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: KkfcColors.danger,
                      backgroundColor: KkfcColors.dangerBg,
                      side: const BorderSide(
                        color: KkfcColors.dangerBorder,
                        width: KkfcBorderWidth.thin,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: KkfcSpace.s12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(KkfcRadius.md),
                      ),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18.0),
                    label: const Text(
                      'Remove Discount',
                      style: TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textSm,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: KkfcSpace.s8),
                ],

                // Smoothly unfolding ID & Holder Name form once an option is chosen
                AnimatedSize(
                  duration: reduceMotion ? Duration.zero : KkfcMotion.durLayout,
                  reverseDuration: reduceMotion
                      ? Duration.zero
                      : KkfcMotion.durExit,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: reduceMotion
                        ? Duration.zero
                        : KkfcMotion.durScreen,
                    reverseDuration: reduceMotion
                        ? Duration.zero
                        : KkfcMotion.durExit,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      if (reduceMotion) return child;
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.0, 0.04),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: selectedType == null
                        ? const SizedBox.shrink(
                            key: ValueKey('checkout-discount-form-empty'),
                          )
                        : Column(
                            key: const ValueKey('checkout-discount-form'),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: KkfcSpace.s12),
                              Container(
                                padding: const EdgeInsets.all(KkfcSpace.s12),
                                decoration: BoxDecoration(
                                  color: KkfcColors.successBg,
                                  borderRadius: BorderRadius.circular(
                                    KkfcRadius.sm,
                                  ),
                                  border: Border.all(
                                    color: KkfcColors.successBorder,
                                  ),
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
                                      padding: EdgeInsets.symmetric(
                                        vertical: KkfcSpace.s8,
                                      ),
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
                                key: const ValueKey(
                                  'checkout-discount-id-input',
                                ),
                                label: _isPwd
                                    ? 'PWD ID Number'
                                    : 'OSCA ID Number',
                                controller: _idNumberController,
                                hint: selectedType.idHint,
                                helperText: _isPwd
                                    ? 'PSGC format: RR-PPMM-BBB-NNNNNNN (5–7 trailing digits)'
                                    : 'Format: OSCA-YYYY-NNNNNN (5–7 trailing digits)',
                                errorText: _idValidationError,
                                hasError: _idValidationError != null,
                                enabled: !_isSubmitting,
                                autocorrect: false,
                                keyboardType: _isPwd
                                    ? TextInputType.number
                                    : TextInputType.text,
                                textInputAction: TextInputAction.next,
                                inputFormatters: _isPwd
                                    ? const [PwdIdInputFormatter()]
                                    : const [SeniorCitizenIdInputFormatter()],
                                onChanged: (_) =>
                                    setState(() => _errorMessage = null),
                              ),
                              const SizedBox(height: KkfcSpace.s12),
                              KkfcTextField.standard(
                                key: const ValueKey(
                                  'checkout-discount-holder-input',
                                ),
                                label: 'Holder Name',
                                controller: _holderNameController,
                                hint: 'e.g. Juan Dela Cruz',
                                enabled: !_isSubmitting,
                                textInputAction: TextInputAction.done,
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(255),
                                ],
                                onChanged: (_) =>
                                    setState(() => _errorMessage = null),
                                onSubmitted: (_) => _handleSubmit(),
                              ),
                            ],
                          ),
                  ),
                ),

                // Smoothly unfolding inline error banner
                AnimatedSize(
                  duration: reduceMotion ? Duration.zero : KkfcMotion.durMicro,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: reduceMotion
                        ? Duration.zero
                        : KkfcMotion.durMicro,
                    child: _errorMessage != null
                        ? Padding(
                            key: ValueKey('discount-err-$_errorMessage'),
                            padding: const EdgeInsets.only(top: KkfcSpace.s12),
                            child: Container(
                              key: const ValueKey(
                                'checkout-discount-error-banner',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: KkfcSpace.s12,
                                vertical: KkfcSpace.s8,
                              ),
                              decoration: BoxDecoration(
                                color: KkfcColors.dangerBg,
                                borderRadius: BorderRadius.circular(
                                  KkfcRadius.sm,
                                ),
                                border: Border.all(
                                  color: KkfcColors.dangerBorder,
                                ),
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
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('discount-err-empty'),
                          ),
                  ),
                ),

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
                          : Text(
                              widget.hasExistingDiscount
                                  ? 'Update Discount'
                                  : 'Apply Discount',
                              style: const TextStyle(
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
      ),
    );
  }

  Widget _buildOptionCard({
    required CheckoutDiscountType type,
    required bool isSelected,
    required int previewTotalCentavos,
    required bool reduceMotion,
  }) {
    final icon = type == CheckoutDiscountType.seniorCitizen
        ? Icons.elderly_outlined
        : Icons.accessible_outlined;
    final dur = reduceMotion ? Duration.zero : KkfcMotion.durMicro;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey(
          'checkout-discount-option-${type.apiValue.toLowerCase()}',
        ),
        onTap: _isSubmitting
            ? null
            : () {
                setState(() {
                  final typeChanged = _selectedType != type;
                  _selectedType = type;
                  _errorMessage = null;
                  if (typeChanged && _idNumberController.text.isNotEmpty) {
                    final formatted = type == CheckoutDiscountType.pwd
                        ? formatPwdIdDigits(_idNumberController.text)
                        : formatSeniorCitizenId(_idNumberController.text);
                    _idNumberController.value = TextEditingValue(
                      text: formatted,
                      selection: TextSelection.collapsed(
                        offset: formatted.length,
                      ),
                    );
                  }
                });
              },
        borderRadius: BorderRadius.circular(KkfcRadius.md),
        child: AnimatedContainer(
          duration: dur,
          curve: KkfcMotion.easeOut,
          decoration: BoxDecoration(
            color: isSelected
                ? KkfcColors.actionTint
                : KkfcColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(KkfcRadius.md),
            border: Border.all(
              color: isSelected ? KkfcColors.action : KkfcColors.border,
              width: isSelected ? 2.0 : 1.0,
            ),
          ),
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
                        color: isSelected
                            ? KkfcColors.actionInk
                            : KkfcColors.ink,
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
              AnimatedSize(
                duration: dur,
                curve: Curves.easeOutCubic,
                child: isSelected
                    ? const Padding(
                        padding: EdgeInsets.only(left: KkfcSpace.s8),
                        child: Icon(
                          Icons.check_circle,
                          color: KkfcColors.action,
                          size: 18.0,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewRow(String label, String value, {bool isBold = false}) {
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
