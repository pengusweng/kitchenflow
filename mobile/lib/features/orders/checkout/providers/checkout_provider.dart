import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/features/orders/checkout/data/repositories/checkout_repository.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/pwd_id_formatter.dart';
import 'package:mobile/features/orders/checkout/presentation/widgets/senior_citizen_id_formatter.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

/// Discount types supported by `POST /orders/:orderId/discount`.
enum CheckoutDiscountType {
  seniorCitizen(
    apiValue: 'SENIOR_CITIZEN',
    label: 'Senior Citizen',
    subtitle: '12% VAT Exempt + 20% Off',
    idHint: 'e.g. OSCA-2026-001234',
  ),
  pwd(
    apiValue: 'PWD',
    label: 'PWD',
    subtitle: '12% VAT Exempt + 20% Off',
    idHint: 'e.g. 13-7604-000-0000123',
  );

  const CheckoutDiscountType({
    required this.apiValue,
    required this.label,
    required this.subtitle,
    required this.idHint,
  });

  final String apiValue;
  final String label;
  final String subtitle;
  final String idHint;
}

/// Preview / offline calculation matching backend `seniorDiscount` rules:
/// VAT (12%) comes off subtotal first, then 20% off the VAT-exclusive amount.
({int vatExemptCentavos, int discountCentavos, int totalCentavos})
calculateStatutoryDiscount(int subtotalCentavos) {
  final vatExclusive = (subtotalCentavos / 1.12).round();
  final vatExempt = subtotalCentavos - vatExclusive;
  final discount = (vatExclusive * 0.20).round();
  final total = vatExclusive - discount;
  return (
    vatExemptCentavos: vatExempt,
    discountCentavos: discount,
    totalCentavos: total,
  );
}

@immutable
class CheckoutState {
  const CheckoutState({
    required this.order,
    this.rawInput = '',
    this.selectedPaymentMethod = 'CASH',
    this.paymentReference,
    this.isProcessing = false,
    this.isApplyingDiscount = false,
    this.isSuccessful = false,
    this.errorMessage,
    this.changeGivenCentavos,
    this.vatExemptCentavos,
    this.appliedDiscountType,
    this.appliedDiscountIdNumber,
    this.appliedDiscountHolderName,
    this.isDiscountPersisted = false,
  });

  final RecentOrder order;
  final String rawInput;
  final String selectedPaymentMethod;
  final String? paymentReference;
  final bool isProcessing;
  final bool isApplyingDiscount;
  final bool isSuccessful;
  final String? errorMessage;
  final int? changeGivenCentavos;
  final int? vatExemptCentavos;
  final CheckoutDiscountType? appliedDiscountType;
  final String? appliedDiscountIdNumber;
  final String? appliedDiscountHolderName;

  /// True if a discount is already persisted on the backend (either loaded on
  /// the order initially or committed during payment). When false, the cashier
  /// can freely change or remove the staged discount before paying.
  final bool isDiscountPersisted;

  /// Whether a discount is already applied to this order.
  bool get hasDiscount =>
      appliedDiscountType != null ||
      (order.discountAmountCentavos != null &&
          order.discountAmountCentavos! > 0);

  /// Parsed amount tendered in integer centavos.
  int get amountTenderedCentavos {
    if (rawInput.isEmpty) return 0;
    final parsed = double.tryParse(rawInput.trim());
    if (parsed == null) return 0;
    return (parsed * 100).round();
  }

  /// Change due back to customer in centavos.
  int get changeCentavos {
    if (changeGivenCentavos != null) return changeGivenCentavos!;
    if (selectedPaymentMethod != 'CASH') return 0;
    final tendered = amountTenderedCentavos;
    return tendered > order.totalCentavos ? tendered - order.totalCentavos : 0;
  }

  /// Remaining unpaid balance in centavos.
  int get remainingBalanceCentavos {
    if (selectedPaymentMethod != 'CASH') return 0;
    final tendered = amountTenderedCentavos;
    return order.totalCentavos > tendered ? order.totalCentavos - tendered : 0;
  }

  /// Whether the selected payment method requires a reference number.
  bool get requiresPaymentReference => selectedPaymentMethod != 'CASH';

  /// Whether the payment meets completion criteria.
  bool get canSubmit {
    if (isProcessing || isSuccessful) return false;
    if (selectedPaymentMethod == 'CASH') {
      return amountTenderedCentavos >= order.totalCentavos;
    }
    final ref = paymentReference?.trim();
    return ref != null && ref.isNotEmpty;
  }

  CheckoutState copyWith({
    RecentOrder? order,
    String? rawInput,
    String? selectedPaymentMethod,
    String? paymentReference,
    bool clearPaymentReference = false,
    bool? isProcessing,
    bool? isApplyingDiscount,
    bool? isSuccessful,
    String? errorMessage,
    bool clearError = false,
    int? changeGivenCentavos,
    int? vatExemptCentavos,
    bool clearDiscount = false,
    CheckoutDiscountType? appliedDiscountType,
    String? appliedDiscountIdNumber,
    String? appliedDiscountHolderName,
    bool? isDiscountPersisted,
  }) {
    return CheckoutState(
      order: order ?? this.order,
      rawInput: rawInput ?? this.rawInput,
      selectedPaymentMethod:
          selectedPaymentMethod ?? this.selectedPaymentMethod,
      paymentReference: clearPaymentReference
          ? null
          : (paymentReference ?? this.paymentReference),
      isProcessing: isProcessing ?? this.isProcessing,
      isApplyingDiscount: isApplyingDiscount ?? this.isApplyingDiscount,
      isSuccessful: isSuccessful ?? this.isSuccessful,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      changeGivenCentavos: changeGivenCentavos ?? this.changeGivenCentavos,
      vatExemptCentavos: clearDiscount
          ? null
          : (vatExemptCentavos ?? this.vatExemptCentavos),
      appliedDiscountType: clearDiscount
          ? null
          : (appliedDiscountType ?? this.appliedDiscountType),
      appliedDiscountIdNumber: clearDiscount
          ? null
          : (appliedDiscountIdNumber ?? this.appliedDiscountIdNumber),
      appliedDiscountHolderName: clearDiscount
          ? null
          : (appliedDiscountHolderName ?? this.appliedDiscountHolderName),
      isDiscountPersisted: clearDiscount
          ? false
          : (isDiscountPersisted ?? this.isDiscountPersisted),
    );
  }
}

final checkoutProvider =
    NotifierProvider.family<CheckoutNotifier, CheckoutState, RecentOrder>(
      CheckoutNotifier.new,
    );

class CheckoutNotifier extends Notifier<CheckoutState> {
  CheckoutNotifier(this.order);

  final RecentOrder order;

  @override
  CheckoutState build() {
    final alreadyDiscounted =
        (order.discountAmountCentavos != null &&
            order.discountAmountCentavos! > 0) ||
        (order.vatExemptCentavos != null && order.vatExemptCentavos! > 0);
    return CheckoutState(
      order: order,
      vatExemptCentavos: order.vatExemptCentavos,
      isDiscountPersisted: alreadyDiscounted,
    );
  }

  void pressDigit(String digit) {
    if (state.isProcessing || state.isSuccessful) return;
    final current = state.rawInput;

    if (digit == '.') {
      if (current.contains('.')) return;
      state = state.copyWith(rawInput: current.isEmpty ? '0.' : '$current.');
      return;
    }

    if (current.contains('.')) {
      final parts = current.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return;
    }

    if (!current.contains('.') && current.length >= 8) return;
    if (current == '0' && digit == '0') return;

    final updated = current == '0' ? digit : '$current$digit';
    state = state.copyWith(rawInput: updated, clearError: true);
  }

  void pressBackspace() {
    if (state.isProcessing || state.isSuccessful) return;
    final current = state.rawInput;
    if (current.isEmpty) return;
    state = state.copyWith(
      rawInput: current.substring(0, current.length - 1),
      clearError: true,
    );
  }

  void clearInput() {
    if (state.isProcessing || state.isSuccessful) return;
    state = state.copyWith(rawInput: '', clearError: true);
  }

  void setExact() {
    if (state.isProcessing || state.isSuccessful) return;
    final pesos = (state.order.totalCentavos / 100).toStringAsFixed(2);
    state = state.copyWith(rawInput: pesos, clearError: true);
  }

  void setPresetAmount(int pesoAmount) {
    if (state.isProcessing || state.isSuccessful) return;
    state = state.copyWith(rawInput: pesoAmount.toString(), clearError: true);
  }

  void addPresetAmount(int pesoAmount) {
    if (state.isProcessing || state.isSuccessful) return;
    final newCentavos = state.amountTenderedCentavos + (pesoAmount * 100);
    final wholePesos = newCentavos ~/ 100;
    final remCentavos = newCentavos % 100;
    final formatted = remCentavos == 0
        ? wholePesos.toString()
        : (newCentavos / 100).toStringAsFixed(2);
    state = state.copyWith(rawInput: formatted, clearError: true);
  }

  void setPaymentMethod(String method) {
    if (state.isProcessing || state.isSuccessful) return;
    final methodChanged = state.selectedPaymentMethod != method;
    state = state.copyWith(
      selectedPaymentMethod: method,
      clearPaymentReference: methodChanged,
      clearError: true,
    );
    if (method != 'CASH') {
      setExact();
    }
  }

  void setPaymentReference(String ref) {
    if (state.isProcessing || state.isSuccessful) return;
    state = state.copyWith(paymentReference: ref, clearError: true);
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(clearError: true);
  }

  static int? parseCentavos(Object? raw) {
    final parsed = switch (raw) {
      num n => n.toDouble(),
      String s => double.tryParse(s.trim()),
      _ => null,
    };
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
    return (parsed * 100).round();
  }

  /// Stages a discount locally on the checkout screen so the cashier can freely
  /// pick, change, or remove it before committing. The actual
  /// `POST /orders/:orderId/discount` call is sent right before payment in
  /// [processPayment]. Returns `null` on success, or a validation error string.
  Future<String?> applyDiscount({
    required CheckoutDiscountType discountType,
    required String idNumber,
    required String holderName,
  }) async {
    if (state.isProcessing ||
        state.isApplyingDiscount ||
        state.isSuccessful ||
        state.isDiscountPersisted) {
      return null;
    }

    final trimmedId = idNumber.trim();
    final trimmedHolder = holderName.trim();
    if (trimmedId.isEmpty) {
      return 'ID number must not be blank.';
    }
    if (discountType == CheckoutDiscountType.pwd &&
        !isValidPwdIdNumber(trimmedId)) {
      return 'PWD ID must match RR-PPMM-BBB-NNNNNNN (5–7 trailing digits).';
    }
    if (discountType == CheckoutDiscountType.seniorCitizen &&
        !isValidSeniorCitizenIdNumber(trimmedId)) {
      return 'OSCA ID must match OSCA-YYYY-NNNNNN (5–7 trailing digits).';
    }
    if (trimmedHolder.isEmpty) {
      return 'Holder name must not be blank.';
    }

    final currentOrder = state.order;
    final baseSubtotal =
        currentOrder.subtotalCentavos ?? currentOrder.totalCentavos;
    final calc = calculateStatutoryDiscount(baseSubtotal);

    final updatedOrder = currentOrder.copyWith(
      subtotalCentavos: baseSubtotal,
      vatExemptCentavos: calc.vatExemptCentavos,
      discountAmountCentavos: calc.discountCentavos,
      discountType: discountType.apiValue,
      totalCentavos: calc.totalCentavos,
    );

    state = state.copyWith(
      order: updatedOrder,
      vatExemptCentavos: calc.vatExemptCentavos,
      appliedDiscountType: discountType,
      appliedDiscountIdNumber: trimmedId,
      appliedDiscountHolderName: trimmedHolder,
      isDiscountPersisted: false,
      clearError: true,
      rawInput: state.selectedPaymentMethod != 'CASH'
          ? (calc.totalCentavos / 100).toStringAsFixed(2)
          : state.rawInput,
    );
    return null;
  }

  /// Removes a locally staged discount and restores the original subtotal as
  /// total. Returns `null` on success, or an error message if already persisted.
  Future<String?> removeDiscount() async {
    if (state.isProcessing ||
        state.isApplyingDiscount ||
        state.isSuccessful ||
        !state.hasDiscount) {
      return null;
    }

    if (state.isDiscountPersisted) {
      return 'This discount is already saved on the server and cannot be removed.';
    }

    final currentOrder = state.order;
    final restoredTotal =
        currentOrder.subtotalCentavos ?? currentOrder.totalCentavos;

    final updatedOrder = RecentOrder(
      id: currentOrder.id,
      brandId: currentOrder.brandId,
      brandName: currentOrder.brandName,
      orderCode: currentOrder.orderCode,
      ticketNumber: currentOrder.ticketNumber,
      channel: currentOrder.channel,
      tableOrPickup: currentOrder.tableOrPickup,
      tab: currentOrder.tab,
      orderStatus: currentOrder.orderStatus,
      statusLabel: currentOrder.statusLabel,
      totalCentavos: restoredTotal,
      subtotalCentavos: currentOrder.subtotalCentavos,
      paymentStatus: currentOrder.paymentStatus,
      notes: currentOrder.notes,
      cancellationReason: currentOrder.cancellationReason,
      confirmedAt: currentOrder.confirmedAt,
      createdAt: currentOrder.createdAt,
      items: currentOrder.items,
      hasLoadedDetails: currentOrder.hasLoadedDetails,
    );

    state = state.copyWith(
      order: updatedOrder,
      clearDiscount: true,
      clearError: true,
      rawInput: state.selectedPaymentMethod != 'CASH'
          ? (restoredTotal / 100).toStringAsFixed(2)
          : state.rawInput,
    );
    return null;
  }

  Future<bool> processPayment() async {
    if (!state.canSubmit) return false;

    state = state.copyWith(isProcessing: true, clearError: true);

    final repo = ref.read(checkoutRepositoryProvider);
    final orderId = state.order.id;
    final method = state.selectedPaymentMethod;

    try {
      // In offline / preview / demo fixtures where orderId is not a backend UUID
      if (orderId.isEmpty ||
          !orderId.contains('-') ||
          orderId.startsWith('ord-')) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final change = state.amountTenderedCentavos > state.order.totalCentavos
            ? state.amountTenderedCentavos - state.order.totalCentavos
            : 0;
        state = state.copyWith(
          isProcessing: false,
          isSuccessful: true,
          isDiscountPersisted: state.hasDiscount,
          changeGivenCentavos: change,
        );
        return true;
      }

      // 1. If a discount is staged locally, commit it via POST /orders/:orderId/discount first.
      if (!state.isDiscountPersisted &&
          state.appliedDiscountType != null &&
          (state.appliedDiscountIdNumber?.trim().isNotEmpty ?? false) &&
          (state.appliedDiscountHolderName?.trim().isNotEmpty ?? false)) {
        final discountResult = await repo.applyDiscount(
          orderId: orderId,
          discountType: state.appliedDiscountType!.apiValue,
          idNumber: state.appliedDiscountIdNumber!.trim(),
          holderName: state.appliedDiscountHolderName!.trim(),
        );

        final currentOrder = state.order;
        final baseSubtotal =
            currentOrder.subtotalCentavos ?? currentOrder.totalCentavos;
        final fallback = calculateStatutoryDiscount(baseSubtotal);
        final serverVatExempt =
            parseCentavos(
              discountResult['vat_exempt_amount'] ??
                  discountResult['vatExemptAmount'],
            ) ??
            fallback.vatExemptCentavos;
        final serverDiscount =
            parseCentavos(
              discountResult['discount_amount'] ??
                  discountResult['discountAmount'],
            ) ??
            fallback.discountCentavos;
        final serverTotal =
            parseCentavos(discountResult['total']) ?? fallback.totalCentavos;

        // Mark persisted immediately so a retryable payment failure never re-POSTs the discount.
        state = state.copyWith(
          order: currentOrder.copyWith(
            subtotalCentavos: baseSubtotal,
            vatExemptCentavos: serverVatExempt,
            discountAmountCentavos: serverDiscount,
            discountType: state.appliedDiscountType!.apiValue,
            totalCentavos: serverTotal,
          ),
          vatExemptCentavos: serverVatExempt,
          isDiscountPersisted: true,
        );
      }

      // 2. Record payment via POST /orders/:orderId/payment using the confirmed total.
      final amountTendered = method == 'CASH'
          ? (state.amountTenderedCentavos / 100.0)
          : (state.order.totalCentavos / 100.0);

      final result = await repo.processPayment(
        orderId: orderId,
        paymentMethod: method,
        amountTendered: amountTendered,
        paymentReference: state.paymentReference,
      );

      final changeCentavos = parseCentavos(
        result['change_amount'] ?? result['changeAmount'],
      );

      state = state.copyWith(
        isProcessing: false,
        isSuccessful: true,
        changeGivenCentavos: changeCentavos,
      );
      return true;
    } on CheckoutException catch (e) {
      state = state.copyWith(isProcessing: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: 'Payment could not be processed. Please try again.',
      );
      return false;
    }
  }
}
