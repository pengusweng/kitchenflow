import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/routes.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/confirmation_step_view.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/order_details_step_view.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/order_flow_header.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/order_flow_stepper.dart';
import 'package:mobile/features/new_order/presentation/widgets/order_flow/review_order_step_view.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';
import 'package:mobile/features/new_order/providers/order_draft_provider.dart';
import 'package:mobile/shared/widgets/app_header.dart';
import 'package:mobile/shared/widgets/kkfc_navigation_drawer.dart';
import 'package:mobile/shared/widgets/kkfc_scaffold.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

const double _kWideBreakpoint = 850.0;
const double _kHeaderCollapseDistance = 84.0;
const double _kMobileHeaderExpandedHeight = 72.0;
const double _kMobileHeaderCollapsedHeight = 44.0;
const double _kWideHeaderExpandedHeight = 76.0;
const double _kWideHeaderCollapsedHeight = 48.0;
const double _kHeaderCollapsedScale = 0.94;
const double _kSheetExpandedRadius = 24.0;
const double _kSheetCollapsedRadius = 14.0;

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
  final ValueNotifier<double> _headerCollapse = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _headerCollapse.dispose();
    super.dispose();
  }

  void _updateCollapseFromMetrics(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    final next = (metrics.pixels / _kHeaderCollapseDistance).clamp(0.0, 1.0);
    if ((next - _headerCollapse.value).abs() > 0.002) {
      _headerCollapse.value = next;
    }
  }

  bool _handleStepScroll(ScrollNotification notification) {
    if (notification.depth == 0) {
      _updateCollapseFromMetrics(notification.metrics);
    }
    return false;
  }

  bool _handleStepMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0) {
      _updateCollapseFromMetrics(notification.metrics);
    }
    return false;
  }

  void _onBack() {
    if (_currentStep > 3) {
      _headerCollapse.value = 0.0;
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
    _headerCollapse.value = 0.0;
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
    final isWide = MediaQuery.sizeOf(context).width >= _kWideBreakpoint;
    final topInset = MediaQuery.paddingOf(context).top;
    final expandedHeaderHeight = isWide
        ? _kWideHeaderExpandedHeight
        : _kMobileHeaderExpandedHeight;
    final collapsedHeaderHeight = isWide
        ? _kWideHeaderCollapsedHeight
        : _kMobileHeaderCollapsedHeight;

    final sheetContent = Column(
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
                child: NotificationListener<ScrollNotification>(
                  onNotification: _handleStepScroll,
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: _handleStepMetrics,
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
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return KkfcScaffold(
      topSafeArea: false,
      bottomSafeArea: false,
      statusBarIconBrightness: Brightness.light,
      drawer: const KkfcNavigationDrawer(),
      body: ColoredBox(
        color: KkfcColors.shell,
        child: Column(
          children: [
            // Collapsible navy app header matching the Menu screen
            ValueListenableBuilder<double>(
              valueListenable: _headerCollapse,
              builder: (context, t, _) {
                final currentHeight = lerpDouble(
                  expandedHeaderHeight,
                  collapsedHeaderHeight,
                  t,
                )!;
                final contentScale = lerpDouble(
                  1.0,
                  _kHeaderCollapsedScale,
                  t,
                )!;
                return AppHeader(
                  title: 'Orders',
                  compact: !isWide,
                  height: currentHeight,
                  topPadding: topInset,
                  contentScale: contentScale,
                );
              },
            ),

            // Curved content sheet rising over the navy shell on mobile and iPad
            Expanded(
              child: ValueListenableBuilder<double>(
                valueListenable: _headerCollapse,
                builder: (context, t, child) {
                  final sheetRadius = lerpDouble(
                    _kSheetExpandedRadius,
                    _kSheetCollapsedRadius,
                    t,
                  )!;
                  return ClipRRect(
                    key: const ValueKey('order-flow-curved-sheet'),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(sheetRadius),
                    ),
                    child: child,
                  );
                },
                child: sheetContent,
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
