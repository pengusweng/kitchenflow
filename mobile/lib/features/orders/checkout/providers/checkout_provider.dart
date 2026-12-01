import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/features/orders/checkout/data/repositories/checkout_repository.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';

@immutable
class CheckoutState {
  const CheckoutState({
    required this.order,
    this.rawInput = '',
    this.selectedPaymentMethod = 'CASH',
    this.paymentReference,
    this.isProcessing = false,
    this.isSuccessful = false,
    this.errorMessage,
    this.changeGivenCentavos,
  });

  final RecentOrder order;
  final String rawInput;
  final String selectedPaymentMethod;
  final String? paymentReference;
  final bool isProcessing;
  final bool isSuccessful;
  final String? errorMessage;
  final int? changeGivenCentavos;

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
    bool? isSuccessful,
    String? errorMessage,
    bool clearError = false,
    int? changeGivenCentavos,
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
      isSuccessful: isSuccessful ?? this.isSuccessful,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      changeGivenCentavos: changeGivenCentavos ?? this.changeGivenCentavos,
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
