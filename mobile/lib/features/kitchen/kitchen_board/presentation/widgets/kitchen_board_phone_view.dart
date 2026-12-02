import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_lane.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_ticket.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/kitchen_board_lane_column.dart';
import 'package:mobile/features/kitchen/kitchen_board/providers/kitchen_board_providers.dart';

/// Compact phone-screen KDS layout that splits kitchen states into swipeable
/// pages paired with a docked bottom status navigation bar:
/// `[Queued] [Acknowledged] [Preparing] [Rework] [QC check] [Ready]`.
class KitchenBoardPhoneView extends StatefulWidget {
  const KitchenBoardPhoneView({
    super.key,
    required this.state,
    this.userRole,
    this.canPassQc = true,
    this.onTicketAction,
    this.onTicketDetails,
    this.initialPageIndex = 0,
  });

  final KitchenBoardState state;
  final UserRole? userRole;
  final bool canPassQc;
  final ValueChanged<KitchenBoardTicket>? onTicketAction;
  final ValueChanged<KitchenBoardTicket>? onTicketDetails;

  /// Initial page index (`0..N-1` mapping to `KitchenBoardLane.values[index]`).
  final int initialPageIndex;

  @override
  State<KitchenBoardPhoneView> createState() => _KitchenBoardPhoneViewState();
}

class _KitchenBoardPhoneViewState extends State<KitchenBoardPhoneView> {
  late final PageController _pageController;
  late int _selectedIndex;
  late final List<GlobalKey> _tabKeys;

  int get _totalPages => KitchenBoardLane.values.length;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialPageIndex.clamp(0, _totalPages - 1);
    _pageController = PageController(initialPage: _selectedIndex);
    _tabKeys = List<GlobalKey>.generate(_totalPages, (_) => GlobalKey());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectPage(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    _ensureTabVisible(index);

    if (!_pageController.hasClients) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,
        duration: KkfcMotion.durScreen,
        curve: KkfcMotion.easeOut,
      );
    }
  }

  void _handlePageChanged(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    _ensureTabVisible(index);
  }

  void _ensureTabVisible(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tabContext = _tabKeys[index].currentContext;
      if (tabContext != null) {
        Scrollable.ensureVisible(
          tabContext,
          alignment: 0.5,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : KkfcMotion.durMicro,
          curve: KkfcMotion.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('kitchen-board-phone-view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: PageView.builder(
            key: const ValueKey('kitchen-board-phone-page-view'),
            controller: _pageController,
            onPageChanged: _handlePageChanged,
            itemCount: _totalPages,
            itemBuilder: (context, index) {
              final lane = KitchenBoardLane.values[index];
              return KitchenBoardLaneColumn(
                lane: lane,
                tickets: widget.state.ticketsForLane(lane),
                loadingTicketIds: widget.state.loadingTicketIds,
                userRole: widget.userRole,
                canPassQc: widget.canPassQc,
                onTicketAction: widget.onTicketAction,
                onTicketDetails: widget.onTicketDetails,
                scrollable: true,
                fullBleed: true,
              );
            },
          ),
        ),
        _buildBottomBar(context),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Container(
      key: const ValueKey('kitchen-board-phone-bottom-bar'),
      decoration: const BoxDecoration(
        color: KkfcColors.surface,
        border: Border(
          top: BorderSide(
            color: KkfcColors.border,
            width: KkfcBorderWidth.thin,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              key: const ValueKey('kitchen-board-phone-bottom-bar-scroll'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: KkfcSpace.s8,
                vertical: KkfcSpace.s4,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: (constraints.maxWidth - KkfcSpace.s16).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (
                      var i = 0;
                      i < KitchenBoardLane.values.length;
                      i++
                    ) ...[
                      if (i > 0) const SizedBox(width: KkfcSpace.s4),
                      _buildBottomTab(
                        tabKey: _tabKeys[i],
                        widgetKey: ValueKey(
                          'kitchen-phone-tab-${KitchenBoardLane.values[i].name}',
                        ),
                        label: KitchenBoardLane.values[i].title,
                        count: widget.state
                            .ticketsForLane(KitchenBoardLane.values[i])
                            .length,
                        dotColor: KitchenBoardLane.values[i].headerForeground,
                        isSelected: _selectedIndex == i,
                        reduceMotion: reduceMotion,
                        onTap: () => _selectPage(i),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBottomTab({
    required GlobalKey tabKey,
    required Key widgetKey,
    required String label,
    required int count,
    required Color? dotColor,
    required bool isSelected,
    required bool reduceMotion,
    required VoidCallback onTap,
  }) {
    final countColor = isSelected ? KkfcColors.onSolid : KkfcColors.ink;
    final labelColor = isSelected ? KkfcColors.onSolid : KkfcColors.ink2;

    return KeyedSubtree(
      key: tabKey,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: widgetKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(KkfcRadius.md),
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : KkfcMotion.durMicro,
            curve: KkfcMotion.easeOut,
            constraints: const BoxConstraints(minWidth: 68.0, minHeight: 52.0),
            padding: const EdgeInsets.symmetric(
              horizontal: KkfcSpace.s12,
              vertical: KkfcSpace.s8,
            ),
            decoration: BoxDecoration(
              color: isSelected ? KkfcColors.selected : Colors.transparent,
              borderRadius: BorderRadius.circular(KkfcRadius.md),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (dotColor != null) ...[
                      Container(
                        width: 10.0,
                        height: 10.0,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(color: Colors.white, width: 1.5)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 5.0),
                    ],
                    Text(
                      '$count',
                      style: TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textBase,
                        fontWeight: KkfcFontWeights.bold,
                        color: countColor,
                        fontFeatures: tabularNumberFeatures,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KkfcSpace.s2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textXs,
                    fontWeight: isSelected
                        ? KkfcFontWeights.bold
                        : KkfcFontWeights.semiBold,
                    color: labelColor,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
