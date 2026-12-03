import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/confirmation_step_view.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/order_details_step_view.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/order_flow_header.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/order_flow_stepper.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_step_view.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/new_order/providers/order_draft_provider.dart';
import 'package:mobile/shared/widgets/kkfc_curved_header_shell.dart';
import 'package:mobile/shared/widgets/kkfc_navigation_drawer.dart';
import 'package:mobile/shared/widgets/kkfc_scaffold.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// The mobile multi-step order flow screen.
/// Starts at Order Details (Step 3), Review (Step 4), Confirm (Step 5).
class MobileOrderFlowScreen extends ConsumerStatefulWidget {
  const MobileOrderFlowScreen({super.key, this.initialStep = 3});

  final int initialStep;

  @override
  ConsumerState<MobileOrderFlowScreen> createState() =>
      _MobileOrderFlowScreenState();
}

class _MobileOrderFlowScreenState extends ConsumerState<MobileOrderFlowScreen> {
  late int _currentStep = (widget.initialStep <= 2) ? 3 : widget.initialStep;
  int _slideDirection = 1;
  final KkfcHeaderCollapseController _headerCollapse =
      KkfcHeaderCollapseController();

  @override
  void dispose() {
    _headerCollapse.dispose();
    super.dispose();
  }

  void _onBack() {
    if (_currentStep > 3) {
      _headerCollapse.reset();
      setState(() {
        _slideDirection = -1;
        _currentStep--;
      });
    } else {
      _closeFlow();
    }
  }

  void _goToStep(int step) {
    if (step == _currentStep) return;
    _headerCollapse.reset();
    setState(() {
      _slideDirection = (step > _currentStep) ? 1 : -1;
      _currentStep = step;
    });
  }

  void _closeFlow() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.menu);
      }
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _onClearOrder() {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear order?'),
        content: const Text(
          'This will remove all items from your current order.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB3261E),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        ref.read(cartProvider.notifier).clear();
        ref.read(orderReferenceProvider.notifier).clear();
        ref.read(activeOrderDraftProvider.notifier).clear();
        ref.read(clientOrderIdProvider.notifier).regenerate();
        _closeFlow();
      }
    });
  }

  String get _stepTitle {
    switch (_currentStep) {
      case 3:
        return 'Order details';
      case 4:
        return 'Review order';
      case 5:
        return 'Confirmation';
      default:
        return 'Order details';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide =
        MediaQuery.sizeOf(context).width >=
        KkfcCurvedHeaderMetrics.wideBreakpoint;

    return KkfcScaffold(
      topSafeArea: false,
      bottomSafeArea: false,
      statusBarIconBrightness: Brightness.light,
      drawer: const KkfcNavigationDrawer(),
      body: KkfcCurvedHeaderShell(
        title: 'Orders',
        compact: !isWide,
        controller: _headerCollapse,
        sheetKey: const ValueKey('order-flow-curved-sheet'),
        body: Column(
          children: [
            // Sub-header: [< Back] Order details (hidden on final Sent step)
            if (_currentStep < 5) ...[
              OrderFlowHeader(
                title: _stepTitle,
                onBack: _onBack,
                onClear: _onClearOrder,
                showClear: false,
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFEDE8DF)),
            ],

            // Stepper: (✓) —— (2) Details —— (3) Review —— (4) Sent
            OrderFlowStepper(
              currentStep: _currentStep,
              onStepTapped: (step) {
                if (step >= 3 && step <= 5) {
                  _goToStep(step);
                } else if (step == 1) {
                  _closeFlow();
                }
              },
            ),

            const Divider(height: 1, thickness: 1, color: Color(0xFFEDE8DF)),

            // Step Body with background canvas wave accents and smooth directional slide & fade animation
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Fluid organic wave landscape & precision contours from the KKFC design system
                  const Positioned.fill(child: KkfcCanvasWaves()),

                  Positioned.fill(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        return SlideTransition(
                          position:
                              Tween<Offset>(
                                begin: Offset(_slideDirection * 0.05, 0),
                                end: Offset.zero,
                              ).animate(
                                CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeOutCubic,
                                ),
                              ),
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isWide ? 680.0 : double.infinity,
                          ),
                          child: _buildCurrentStepView(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStepView() {
    switch (_currentStep) {
      case 3:
        return KeyedSubtree(
          key: const ValueKey('step-3-details'),
          child: OrderDetailsStepView(onContinue: () => _goToStep(4)),
        );
      case 4:
        return KeyedSubtree(
          key: const ValueKey('step-4-review'),
          child: ReviewOrderStepView(
            onConfirm: () => _goToStep(5),
            onCancelOrder: () {
              ref.read(cartProvider.notifier).clear();
              ref.read(orderReferenceProvider.notifier).clear();
              ref.read(activeOrderDraftProvider.notifier).clear();
              ref.read(clientOrderIdProvider.notifier).regenerate();
              _closeFlow();
            },
          ),
        );
      case 5:
        return KeyedSubtree(
          key: const ValueKey('step-5-confirm'),
          child: ConfirmationStepView(
            onDone: () {
              ref.read(cartProvider.notifier).clear();
              ref.read(orderReferenceProvider.notifier).clear();
              ref.read(activeOrderDraftProvider.notifier).clear();
              _closeFlow();
            },
            onCancelOrder: () {
              ref.read(cartProvider.notifier).clear();
              ref.read(orderReferenceProvider.notifier).clear();
              ref.read(activeOrderDraftProvider.notifier).clear();
            },
          ),
        );
      default:
        return KeyedSubtree(
          key: const ValueKey('step-3-details'),
          child: OrderDetailsStepView(onContinue: () => _goToStep(4)),
        );
    }
  }
}
