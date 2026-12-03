import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/new_order/providers/order_draft_provider.dart';
import 'package:mobile/features/orders/cancel/data/models/cancel_order_models.dart';
import 'package:mobile/features/orders/cancel/data/models/cancel_order_outcome.dart';
import 'package:mobile/features/orders/cancel/data/repositories/cancel_order_repository.dart';
import 'package:mobile/features/orders/cancel/data/seed/sample_cancel_order.dart';
import 'package:mobile/features/orders/cancel/presentation/widgets/cancel_order_bottom_bar.dart';
import 'package:mobile/features/orders/cancel/presentation/widgets/cancel_order_confirmed_card.dart';
import 'package:mobile/features/orders/cancel/presentation/widgets/cancel_order_error_banner.dart';
import 'package:mobile/features/orders/cancel/presentation/widgets/cancel_order_info_card.dart';
import 'package:mobile/features/orders/cancel/presentation/widgets/cancel_order_reason_section.dart';
import 'package:mobile/shared/widgets/kkfc_curved_header_shell.dart';
import 'package:mobile/shared/widgets/kkfc_navigation_drawer.dart';
import 'package:mobile/shared/widgets/kkfc_scaffold.dart';

/// Cancel order screen matching the redesigned mobile workflow:
/// 1. Initial State: Order info card, reason field, disclaimer, "Keep order" and "Cancel order" buttons.
/// 2. Validation Error: Red border, error message "Enter a reason for cancelling (up to 280 characters)."
/// 3. Active Typing: Blue border, dynamic counter "X/280 characters".
/// 4. Cancelled State: Green checkmark badge, "Order cancelled" card, "Back to menu" button.
///
/// Only SUPERVISOR and SUPERADMIN roles are authorized to cancel orders.
class CancelOrderScreen extends ConsumerStatefulWidget {
  const CancelOrderScreen({
    super.key,
    this.brandId,
    this.orderId,
    this.orderCode,
    this.ticketNumber,
    this.kitchenStage,
    this.initialStep = CancelOrderStep.review,
    this.initialReason,
    this.ticket = sampleCancelOrder,
    this.onKeepOrder,
    this.onReturnToOrder,
    this.onBackToMenu,
    this.onRefresh,
  });

  /// Optional brand ID for context.
  final String? brandId;

  /// Real order UUID. Enables live cancellation request to the server.
  final String? orderId;

  /// Display code for the order (e.g. 'ORD-2026-1105-017' or 'GC-00001').
  final String? orderCode;

  /// Kitchen ticket identifier (e.g. 'T-017').
  final String? ticketNumber;

  /// Kitchen stage description.
  final String? kitchenStage;

  /// Initial step (for compatibility with step enum).
  final CancelOrderStep initialStep;

  /// Optional prefilled reason.
  final String? initialReason;

  final CancelOrderTicket ticket;

  final VoidCallback? onKeepOrder;
  final VoidCallback? onReturnToOrder;
  final VoidCallback? onBackToMenu;
  final VoidCallback? onRefresh;

  @override
  ConsumerState<CancelOrderScreen> createState() => _CancelOrderScreenState();
}

class _CancelOrderScreenState extends ConsumerState<CancelOrderScreen> {
  late final TextEditingController _reasonController;
  late final FocusNode _focusNode;

  late bool _isCancelled;
  late bool _hasError;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _isCancelled = widget.initialStep == CancelOrderStep.cancelled;
    _hasError = widget.initialStep == CancelOrderStep.reasonRequired;
    _reasonController = TextEditingController(text: widget.initialReason ?? '');
    _focusNode = FocusNode();

    _reasonController.addListener(() {
      if (_hasError && _reasonController.text.trim().isNotEmpty) {
        setState(() {
          _hasError = false;
        });
      } else {
        setState(() {});
      }
    });

    _focusNode.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String get _displayOrderCode {
    if (widget.orderCode != null && widget.orderCode!.isNotEmpty) {
      return widget.orderCode!;
    }
    final draft = ref.watch(activeOrderDraftProvider);
    if (draft != null && draft.orderCode.isNotEmpty) {
      return draft.orderCode;
    }
    return widget.orderId ?? 'ORD-2026-1105-017';
  }

  String get _displayTicketNumber {
    if (widget.ticketNumber != null && widget.ticketNumber!.isNotEmpty) {
      return widget.ticketNumber!;
    }
    final draft = ref.watch(activeOrderDraftProvider);
    if (draft?.ticketNumber != null && draft!.ticketNumber!.isNotEmpty) {
      return draft.ticketNumber!;
    }
    return widget.ticket.number.isNotEmpty ? widget.ticket.number : 'T-017';
  }

  String get _displayKitchenStage {
    if (widget.kitchenStage != null && widget.kitchenStage!.isNotEmpty) {
      return widget.kitchenStage!;
    }
    return 'Queued · preparation not started';
  }

  Future<void> _handleCancelOrder() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() {
        _hasError = true;
      });
      return;
    }

    // Role check: only supervisors and superadmins may cancel
    final userRole = ref.read(userRoleProvider);
    if (userRole != null && !userRole.canCancelOrder) {
      setState(() {
        _hasError = false;
        _errorMessage = 'Only supervisors and superadmins may cancel orders.';
      });
      return;
    }

    setState(() {
      _hasError = false;
      _submitting = true;
      _errorMessage = null;
    });

    final effectiveOrderId =
        widget.orderId ?? ref.read(activeOrderDraftProvider)?.orderId;

    if (effectiveOrderId == null) {
      // Demo mode: simulate cancellation locally
      setState(() {
        _submitting = false;
        _isCancelled = true;
      });
      return;
    }

    // Live mode: POST /orders/:orderId/cancel (no brandId needed)
    final result = await ref
        .read(cancelOrderRepositoryProvider)
        .cancel(orderId: effectiveOrderId, reason: reason);

    if (!mounted) return;

    setState(() {
      _submitting = false;
      switch (result) {
        case CancelOrderAccepted():
          _isCancelled = true;
        case CancelOrderDenied(:final message, :final statusCode):
          _errorMessage = _resolveErrorMessage(message, statusCode: statusCode);
      }
    });
  }

  String _resolveErrorMessage(String rawMessage, {int? statusCode}) {
    if (statusCode == 403 || rawMessage == '403') {
      return 'Only supervisors and superadmins may cancel orders.';
    }
    if (rawMessage.contains('ORDER_ALREADY_CANCELLED')) {
      return 'Order is already cancelled.';
    }
    if (rawMessage.contains('ORDER_ALREADY_COMPLETED')) {
      return 'Cannot cancel order. Order is already completed.';
    }
    if (rawMessage.contains('KITCHEN_TICKET_INVALID_STATUS')) {
      return 'Cannot cancel ticket. Ticket has already been handed over.';
    }
    if (statusCode == 409 && rawMessage.isEmpty) {
      return 'Completed orders or handed-over tickets cannot be cancelled.';
    }
    return rawMessage;
  }

  void _handleKeepOrder() {
    if (widget.onKeepOrder != null) {
      widget.onKeepOrder!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      _navigate(widget.orderId != null ? AppRoutes.orders : AppRoutes.menu);
    }
  }

  void _handleBackToMenu() {
    ref.read(cartProvider.notifier).clear();
    ref.read(orderReferenceProvider.notifier).clear();
    ref.read(activeOrderDraftProvider.notifier).clear();
    ref.read(clientOrderIdProvider.notifier).regenerate();

    if (widget.onBackToMenu != null) {
      widget.onBackToMenu!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.menu);
    } else {
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.menu, (route) => false);
    }
  }

  void _navigate(String location) {
    GoRouter.maybeOf(context)?.go(location);
  }

  @override
  Widget build(BuildContext context) {
    final userRole = ref.watch(userRoleProvider);
    final isUnauthorizedRole = userRole != null && !userRole.canCancelOrder;
    final canCancel = !isUnauthorizedRole;
    final roleErrorMessage = isUnauthorizedRole
        ? 'Only supervisors and superadmins may cancel orders.'
        : null;
    final displayedErrorMessage = _errorMessage ?? roleErrorMessage;

    return KkfcScaffold(
      topSafeArea: false,
      statusBarIconBrightness: Brightness.light,
      drawer: const KkfcNavigationDrawer(),
      body: KkfcCurvedHeaderShell(
        title: 'Orders',
        compact: true,
        showLogout: false,
        body: Container(
          color: const Color(0xFFF7F4EE),
          child: Column(
            children: [
              if (!_isCancelled) ...[
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 14.0,
                  ),
                  child: const Text(
                    'Cancel order',
                    style: TextStyle(
                      fontFamily: KkfcFonts.ibmPlexSans,
                      fontSize: 20.0,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF19293E),
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFEDE8DF),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CancelOrderInfoCard(
                          orderCode: _displayOrderCode,
                          ticketNumber: _displayTicketNumber,
                          kitchenStage: _displayKitchenStage,
                        ),
                        const SizedBox(height: 20.0),
                        CancelOrderReasonSection(
                          controller: _reasonController,
                          focusNode: _focusNode,
                          hasError: _hasError,
                        ),
                        if (displayedErrorMessage != null) ...[
                          const SizedBox(height: 16.0),
                          CancelOrderErrorBanner(
                            message: displayedErrorMessage,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                CancelOrderBottomBar(
                  submitting: _submitting,
                  canCancel: canCancel,
                  onKeepOrder: _handleKeepOrder,
                  onCancelOrder: _handleCancelOrder,
                ),
              ] else ...[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(
                      top: 24.0,
                      left: 16.0,
                      right: 16.0,
                      bottom: 24.0,
                    ),
                    child: CancelOrderConfirmedCard(
                      orderCode: _displayOrderCode,
                      ticketNumber: _displayTicketNumber,
                    ),
                  ),
                ),
                CancelOrderCancelledBar(onBackToMenu: _handleBackToMenu),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
