import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_ticket.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/kitchen_board_error_banner.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/kitchen_board_lanes_view.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/kitchen_board_toolbar.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/ticket_status_dialog/kitchen_ticket_status_dialog.dart';
import 'package:mobile/features/kitchen/kitchen_board/providers/kitchen_board_providers.dart';
import 'package:mobile/shared/widgets/kkfc_curved_header_shell.dart';
import 'package:mobile/shared/widgets/kkfc_navigation_drawer.dart';
import 'package:mobile/shared/widgets/kkfc_scaffold.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// Main Kitchen Display System (KDS) four-lane board screen.
class KitchenBoardScreen extends ConsumerStatefulWidget {
  const KitchenBoardScreen({
    super.key,
    this.showLogout = true,
    this.onTicketDetails,
    this.onAvailability,
    this.imagePicker,
    this.onPickImage,
  });

  final bool showLogout;
  final ValueChanged<KitchenBoardTicket>? onTicketDetails;
  final VoidCallback? onAvailability;
  final ImagePicker? imagePicker;
  final Future<XFile?> Function(ImageSource source)? onPickImage;

  static String _roleLabelFor(UserRole? role) => switch (role) {
    UserRole.kitchenStaff => 'Kitchen Staff',
    UserRole.kitchenHead => 'Kitchen Head',
    UserRole.supervisor => 'Supervisor',
    UserRole.superadmin => 'Superadmin',
    _ => 'Kitchen Head',
  };

  @override
  ConsumerState<KitchenBoardScreen> createState() => _KitchenBoardScreenState();
}

class _KitchenBoardScreenState extends ConsumerState<KitchenBoardScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _entranceController;
  late final Animation<double> _boardFade;
  late final Animation<Offset> _boardSlide;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _boardFade = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _boardSlide = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(_boardFade);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_entranceController.isAnimating && !_entranceController.isCompleted) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _entranceController.value = 1.0;
      } else {
        _entranceController.forward();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _entranceController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(kitchenBoardProvider.notifier).refresh(force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(sessionTokenProvider, (previous, next) {
      if (next != null && next != previous) {
        ref.read(kitchenBoardProvider.notifier).refresh(force: true);
      }
    });

    ref.watch(userRoleInitializerProvider);
    final boardState = ref.watch(kitchenBoardProvider);
    final userRole = ref.watch(userRoleProvider);
    final roleLabel = KitchenBoardScreen._roleLabelFor(userRole);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return KkfcScaffold(
      topSafeArea: false,
      statusBarIconBrightness: Brightness.light,
      drawer: const KkfcNavigationDrawer(),
      body: KkfcCurvedHeaderShell(
        title: 'Kitchen',
        role: roleLabel,
        showLogout: widget.showLogout,
        body: ColoredBox(
          color: KkfcColors.canvas,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KitchenBoardToolbar(
                activeCount: boardState.activeCount,
                updatedAt: boardState.updatedAt,
                isRefreshing: boardState.isRefreshing || boardState.isLoading,
                isReadOnly: userRole?.isKitchenReadOnlyExceptQc ?? false,
                readOnlyText: 'QC check and handover only',
                onRefresh: () =>
                    ref.read(kitchenBoardProvider.notifier).refresh(),
              ),
              AnimatedSwitcher(
                duration: reduceMotion ? Duration.zero : KkfcMotion.durOverlay,
                reverseDuration: reduceMotion
                    ? Duration.zero
                    : KkfcMotion.durExit,
                switchInCurve: KkfcMotion.easeOut,
                switchOutCurve: KkfcMotion.easeIn,
                transitionBuilder: (child, animation) => SizeTransition(
                  sizeFactor: animation,
                  alignment: Alignment.topCenter,
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: boardState.errorMessage != null
                    ? KitchenBoardErrorBanner(
                        key: ValueKey(
                          'error-banner-${boardState.errorMessage}',
                        ),
                        message: boardState.errorMessage!,
                        onRetry: () =>
                            ref.read(kitchenBoardProvider.notifier).refresh(),
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Fluid organic wave landscape & precision contours from the KKFC design system
                    const Positioned.fill(child: KkfcCanvasWaves()),

                    // Responsive KDS 4-lane board
                    Positioned.fill(
                      child: SlideTransition(
                        position: _boardSlide,
                        child: FadeTransition(
                          opacity: _boardFade,
                          child: RepaintBoundary(
                            child: KitchenBoardLanesView(
                              state: boardState,
                              userRole: userRole,
                              canPassQc: userRole?.canPassQc ?? false,
                              onTicketAction: (ticket) =>
                                  showKitchenTicketStatusDialog(
                                    context,
                                    ticket: ticket,
                                    imagePicker: widget.imagePicker,
                                    onPickImage: widget.onPickImage,
                                  ),
                              onTicketDetails:
                                  widget.onTicketDetails ??
                                  (ticket) => showKitchenTicketStatusDialog(
                                    context,
                                    ticket: ticket,
                                    imagePicker: widget.imagePicker,
                                    onPickImage: widget.onPickImage,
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
          ),
        ),
      ),
    );
  }
}
