import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';
import 'package:mobile/features/new_order/data/models/order_draft_models.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_brand_group.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_items_card.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_meta_card.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/new_order/providers/order_draft_provider.dart';
import 'package:mobile/features/order_entry/data/repositories/order_entry_repository.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/presentation/widgets/void_order_confirm_dialog.dart';
import 'package:mobile/shared/widgets/toast/kkfc_toaster.dart';

export 'review_order_brand_group.dart';
export 'review_order_items_card.dart';
export 'review_order_meta_card.dart';

/// Step 4: Review order details and line items before confirming.
/// Sends confirmation via POST /orders/:orderId/confirm.
class ReviewOrderStepView extends ConsumerStatefulWidget {
  const ReviewOrderStepView({
    super.key,
    required this.onConfirm,
    this.onCancelOrder,
    this.cooldownDuration = const Duration(seconds: 3),
  });

  final VoidCallback onConfirm;
  final VoidCallback? onCancelOrder;
  final Duration cooldownDuration;

  @override
  ConsumerState<ReviewOrderStepView> createState() =>
      _ReviewOrderStepViewState();
}

class _ReviewOrderStepViewState extends ConsumerState<ReviewOrderStepView>
    with SingleTickerProviderStateMixin {
  bool _isSubmitting = false;
  late final AnimationController _cooldownController;

  @override
  void initState() {
    super.initState();
    _cooldownController = AnimationController(
      vsync: this,
      duration: widget.cooldownDuration,
    );

    if (widget.cooldownDuration > Duration.zero) {
      _cooldownController.forward();
    }
  }

  @override
  void dispose() {
    _cooldownController.dispose();
    super.dispose();
  }

  bool get _isCooldownActive =>
      widget.cooldownDuration > Duration.zero &&
      !_cooldownController.isCompleted;

  Future<void> _onVoidOrder(
    BuildContext context, {
    required MenuChannel channel,
    required String effectiveReference,
    required int totalCentavos,
  }) async {
    if (_isSubmitting) return;

    final draft = ref.read(activeOrderDraftProvider);
    final displayTicketNumber = draft?.ticketNumber ?? 'Draft';
    final displayOrderCode = (draft != null && draft.orderCode.isNotEmpty)
        ? draft.orderCode
        : 'Draft Order';
    final realOrderId = draft?.orderId;
    final userRole = ref.read(userRoleProvider);

    final summaryOrder = RecentOrder(
      id: realOrderId ?? '',
      orderCode: displayOrderCode,
      ticketNumber: displayTicketNumber,
      channel: channel.label,
      tableOrPickup: effectiveReference,
      tab: RecentOrderTab.open,
      statusLabel: 'Draft',
      totalCentavos: totalCentavos,
      orderStatus: 'DRAFT',
      paymentStatus: 'UNPAID',
      createdAt: DateTime.now(),
      items: const [],
    );

    final voided = await showVoidOrderConfirmDialog(
      context,
      order: summaryOrder,
      description:
          'This will permanently void this draft order and return to the menu. This action cannot be undone.',
      onConfirm: () async {
        if (realOrderId != null && realOrderId.isNotEmpty) {
          final repo = ref.read(orderEntryRepositoryProvider);
          try {
            await repo.voidDraftOrder(orderId: realOrderId);
          } on DioException catch (e) {
            final data = e.response?.data;
            final code = data is Map ? data['code'] : null;
            if (e.response?.statusCode == 400 &&
                code == 'VOID_NOT_ALLOWED_FOR_PLATFORM' &&
                (userRole == null || userRole.canCancelOrder)) {
              try {
                await repo.cancelDraftOrder(orderId: realOrderId);
              } catch (cancelErr) {
                return _extractErrorMessage(
                  cancelErr,
                  fallback: 'Could not void order. Please try again.',
                );
              }
            } else {
              return _extractErrorMessage(
                e,
                fallback: 'Could not void order. Please try again.',
              );
            }
          } catch (e) {
            return _extractErrorMessage(
              e,
              fallback: 'Could not void order. Please try again.',
            );
          }
        }
        return null;
      },
    );

    if (voided == true && mounted) {
      ref.read(cartProvider.notifier).clear();
      ref.read(orderReferenceProvider.notifier).clear();
      ref.read(activeOrderDraftProvider.notifier).clear();
      ref.read(clientOrderIdProvider.notifier).regenerate();

      if (context.mounted && Overlay.maybeOf(context, rootOverlay: true) != null) {
        KkfcToaster.success(context, message: 'Order voided.');
      }

      if (widget.onCancelOrder != null) {
        widget.onCancelOrder!();
      } else if (context.mounted) {
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.go(AppRoutes.menu);
        } else {
          Navigator.of(context).maybePop();
        }
      }
    }
  }

  Future<void> _onConfirmAndSend() async {
    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      final draft = ref.read(activeOrderDraftProvider);
      final String orderId = (draft != null && draft.orderId.isNotEmpty)
          ? draft.orderId
          : ref.read(clientOrderIdProvider);

      final currentRef = ref.read(orderReferenceProvider);
      final confirmed = await ref
          .read(orderEntryRepositoryProvider)
          .confirmOrder(orderId: orderId);

      final confirmedDraft = OrderDraft.fromJson(confirmed).copyWith(
        tableReference:
            (confirmed['table_reference'] as String?) ??
            draft?.tableReference ??
            (currentRef.isNotEmpty ? currentRef : null),
      );
      ref.read(cartProvider.notifier).clear();
      ref.read(orderReferenceProvider.notifier).clear();
      ref.read(activeOrderDraftProvider.notifier).set(confirmedDraft);

      if (mounted) {
        setState(() => _isSubmitting = false);
        widget.onConfirm();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        final message = _extractErrorMessage(e);
        if (e is DioException && e.response?.statusCode == 400) {
          ref.invalidate(menuItemsProvider);
        }
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: const Color(0xFFB42318),
          ),
        );
      }
    }
  }

  String _extractErrorMessage(
    Object error, {
    String fallback = 'Could not confirm order. Please try again.',
  }) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final message = data['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
      final statusCode = error.response?.statusCode;
      if (statusCode != null) {
        return 'Server returned error ($statusCode). Please try again.';
      }
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final channel = ref.watch(menuChannelProvider);
    final reference = ref.watch(orderReferenceProvider);
    final cart = ref.watch(cartProvider);
    final total = ref.watch(cartTotalProvider);
    final itemCount = ref.watch(cartCountProvider);
    final draft = ref.watch(activeOrderDraftProvider);
    final assignedBrands = ref.watch(assignedBrandsProvider);
    final activeBrand = ref.watch(activeBrandProvider);
    final userRole = ref.watch(userRoleProvider);

    // Cashiers, supervisors, and superadmins may void an unpaid draft order.
    final canVoid = userRole?.canVoidOrder ?? (userRole == null);

    final lineCount = cart.length;
    final effectiveReference = reference.isNotEmpty
        ? reference
        : (draft?.tableReference ??
              (channel == MenuChannel.dineIn ? 'Table 7' : 'Pickup'));

    final brandGroups = groupCartLines(cart, assignedBrands, activeBrand);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              ReviewOrderMetaCard(
                channel: channel,
                reference: effectiveReference,
              ),
              const SizedBox(height: 14),
              ReviewOrderItemsCard(
                brandGroups: brandGroups,
                channel: channel,
                lineCount: lineCount,
                itemCount: itemCount,
                total: total,
              ),
            ],
          ),
        ),

        // Bottom Action Bar: "Confirm and send" & "Cancel order"
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: SafeArea(
            top: false,
            child: AnimatedBuilder(
              animation: _cooldownController,
              builder: (context, _) {
                final isCoolingDown = _isCooldownActive;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Cooldown progress loading bar
                    if (isCoolingDown) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(KkfcRadius.sm),
                        child: SizedBox(
                          height: 4.0,
                          width: double.infinity,
                          child: LinearProgressIndicator(
                            key: const ValueKey(
                              'confirm-cooldown-progress-bar',
                            ),
                            value: _cooldownController.value,
                            backgroundColor: KkfcColors.border,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              KkfcColors.action,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8.0),
                    ],
                    SizedBox(
                      height: 52,
                      width: double.infinity,
                      child: Material(
                        color: _isSubmitting
                            ? const Color(0xFF8B4722)
                            : (isCoolingDown
                                  ? const Color(0xFFC5A28D)
                                  : const Color(0xFFA8562A)),
                        borderRadius: BorderRadius.circular(10.0),
                        child: InkWell(
                          key: const ValueKey('confirm-and-send-button'),
                          borderRadius: BorderRadius.circular(10.0),
                          onTap: (_isSubmitting || isCoolingDown)
                              ? null
                              : _onConfirmAndSend,
                          child: Center(
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.restaurant,
                                        color: isCoolingDown
                                            ? Colors.white.withValues(
                                                alpha: 0.75,
                                              )
                                            : Colors.white,
                                        size: 18.0,
                                      ),
                                      const SizedBox(width: 8.0),
                                      Text(
                                        'Confirm and send',
                                        style: TextStyle(
                                          fontFamily: KkfcFonts.ibmPlexSans,
                                          fontSize: 16.0,
                                          fontWeight: FontWeight.w700,
                                          color: isCoolingDown
                                              ? Colors.white.withValues(
                                                  alpha: 0.75,
                                                )
                                              : Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                    if (canVoid) ...[
                      const SizedBox(height: 8.0),
                      TextButton(
                        key: const ValueKey('void-order-button'),
                        onPressed: _isSubmitting
                            ? null
                            : () => _onVoidOrder(
                                context,
                                channel: channel,
                                effectiveReference: effectiveReference,
                                totalCentavos: total,
                              ),
                        child: const Text(
                          'Void order',
                          style: TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: 15.0,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB42318),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
