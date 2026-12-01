import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/features/orders/checkout/data/repositories/checkout_repository.dart';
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
    idHint: 'e.g. PWD-2026-001234',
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
    CheckoutDiscountType? appliedDiscountType,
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
      vatExemptCentavos: vatExemptCentavos ?? this.vatExemptCentavos,
      appliedDiscountType: appliedDiscountType ?? this.appliedDiscountType,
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
    return CheckoutState(order: order);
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
    final currentPesos = state.amountTenderedCentavos / 100;
    final newPesos = currentPesos + pesoAmount;
    state = state.copyWith(
      rawInput: newPesos.toStringAsFixed(0),
      clearError: true,
    );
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

  /// Applies a discount via `POST /orders/:orderId/discount` and updates the
  /// order's subtotal/discount/total in state. Returns `null` on success, or an
  /// error message string on failure.
  Future<String?> applyDiscount({
    required CheckoutDiscountType discountType,
    required String idNumber,
    required String holderName,
  }) async {
    if (state.isProcessing || state.isApplyingDiscount || state.isSuccessful) {
      return null;
    }

    final trimmedId = idNumber.trim();
    final trimmedHolder = holderName.trim();
    if (trimmedId.isEmpty) {
      return 'ID number must not be blank.';
    }
    if (trimmedHolder.isEmpty) {
      return 'Holder name must not be blank.';
    }

    state = state.copyWith(isApplyingDiscount: true, clearError: true);

    final repo = ref.read(checkoutRepositoryProvider);
    final currentOrder = state.order;
    final orderId = currentOrder.id;
    final baseSubtotal =
        currentOrder.subtotalCentavos ?? currentOrder.totalCentavos;

    try {
      int vatExemptCentavos;
      int discountCentavos;
      int newTotalCentavos;

      // In offline / preview / demo fixtures where orderId is not a backend UUID
      if (orderId.isEmpty ||
          !orderId.contains('-') ||
          orderId.startsWith('ord-')) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        final calc = calculateStatutoryDiscount(baseSubtotal);
        vatExemptCentavos = calc.vatExemptCentavos;
        discountCentavos = calc.discountCentavos;
        newTotalCentavos = calc.totalCentavos;
      } else {
        final result = await repo.applyDiscount(
          orderId: orderId,
          discountType: discountType.apiValue,
          idNumber: trimmedId,
          holderName: trimmedHolder,
        );
        final fallback = calculateStatutoryDiscount(baseSubtotal);
        vatExemptCentavos =
            parseCentavos(
              result['vat_exempt_amount'] ?? result['vatExemptAmount'],
            ) ??
            fallback.vatExemptCentavos;
        discountCentavos =
            parseCentavos(
              result['discount_amount'] ?? result['discountAmount'],
            ) ??
            fallback.discountCentavos;
        newTotalCentavos =
            parseCentavos(result['total']) ?? fallback.totalCentavos;
      }

      final updatedOrder = currentOrder.copyWith(
        subtotalCentavos: baseSubtotal,
        discountAmountCentavos: discountCentavos,
        totalCentavos: newTotalCentavos,
      );

      state = state.copyWith(
        order: updatedOrder,
        isApplyingDiscount: false,
        vatExemptCentavos: vatExemptCentavos,
        appliedDiscountType: discountType,
        rawInput: state.selectedPaymentMethod != 'CASH'
            ? (newTotalCentavos / 100).toStringAsFixed(2)
            : state.rawInput,
      );
      return null;
    } on CheckoutException catch (e) {
      state = state.copyWith(isApplyingDiscount: false);
      return e.message;
    } catch (_) {
      state = state.copyWith(isApplyingDiscount: false);
      return 'Discount could not be applied. Please try again.';
    }
  }

  Future<bool> processPayment() async {
    if (!state.canSubmit) return false;

    state = state.copyWith(isProcessing: true, clearError: true);

    final repo = ref.read(checkoutRepositoryProvider);
    final orderId = state.order.id;
    final method = state.selectedPaymentMethod;
    final amountTendered = method == 'CASH'
        ? (state.amountTenderedCentavos / 100.0)
        : (state.order.totalCentavos / 100.0);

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
          changeGivenCentavos: change,
        );
        return true;
      }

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
      state = state.copyWith(
        isProcessing: false,
        errorMessage: e.message,
      );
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
