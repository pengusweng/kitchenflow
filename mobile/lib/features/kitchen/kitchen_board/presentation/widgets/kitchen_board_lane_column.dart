import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_lane.dart';
import 'package:mobile/features/kitchen/kitchen_board/data/models/kitchen_board_ticket.dart';
import 'package:mobile/features/kitchen/kitchen_board/presentation/widgets/kitchen_board_lane_header.dart';
import 'package:mobile/shared/widgets/kitchen_ticket_card/kitchen_ticket_card.dart';
import 'package:mobile/shared/widgets/status_badge/kkfc_status.dart';

/// A single sunken lane column on the KDS board containing a
/// [KitchenBoardLaneHeader] and either an empty-state placeholder or a list of
/// [KitchenTicketCard] components.
class KitchenBoardLaneColumn extends StatelessWidget {
  const KitchenBoardLaneColumn({
    super.key,
    required this.lane,
    required this.tickets,
    required this.loadingTicketIds,
    this.userRole,
    this.canPassQc = true,
    this.onTicketAction,
    this.onTicketDetails,
    this.scrollable = true,
    this.fullBleed = false,
  });

  final KitchenBoardLane lane;
  final List<KitchenBoardTicket> tickets;
  final Set<String> loadingTicketIds;
  final UserRole? userRole;
  final bool canPassQc;
  final ValueChanged<KitchenBoardTicket>? onTicketAction;
  final ValueChanged<KitchenBoardTicket>? onTicketDetails;
  final bool scrollable;
  final bool fullBleed;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final Widget body;
    if (tickets.isEmpty) {
      body = Padding(
        key: ValueKey('lane-empty-${lane.name}'),
        padding: const EdgeInsets.only(
          top: KkfcSpace.s24,
          left: KkfcSpace.s16,
          right: KkfcSpace.s16,
          bottom: KkfcSpace.s32,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: Text(
            lane.emptyMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: KkfcTextSizes.textMd,
              fontWeight: KkfcFontWeights.regular,
              color: KkfcColors.ink2,
            ),
          ),
        ),
      );
    } else {
      final cards = <Widget>[
        for (var i = 0; i < tickets.length; i++) ...[
          if (i > 0) const SizedBox(height: KkfcSpace.s12),
          RepaintBoundary(
            key: ValueKey('ticket-entry-${tickets[i].kitchenTicketId}'),
            child: _buildTicketCard(tickets[i]),
          ),
        ],
      ];

      body = scrollable
          ? ListView(
              key: ValueKey('lane-list-${lane.name}'),
              padding: const EdgeInsets.all(10.0),
              children: cards,
            )
          : Padding(
              key: ValueKey('lane-column-${lane.name}'),
              padding: const EdgeInsets.all(10.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: cards,
              ),
            );
    }

    final animatedBody = AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : KkfcMotion.durLayout,
      reverseDuration: reduceMotion ? Duration.zero : KkfcMotion.durExit,
      switchInCurve: KkfcMotion.easeOut,
      switchOutCurve: KkfcMotion.easeIn,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [...previousChildren, ?currentChild],
      ),
      child: body,
    );

    return Container(
      key: ValueKey('kitchen-lane-${lane.name}'),
      decoration: BoxDecoration(
        color: fullBleed ? Colors.transparent : KkfcColors.canvasSunken,
        borderRadius: fullBleed
            ? BorderRadius.zero
            : BorderRadius.circular(KkfcRadius.lg),
      ),
      child: Column(
        mainAxisSize: scrollable ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KitchenBoardLaneHeader(
            lane: lane,
            count: tickets.length,
            fullBleed: fullBleed,
          ),
          if (scrollable)
            Expanded(child: animatedBody)
          else
            AnimatedSize(
              duration: reduceMotion ? Duration.zero : KkfcMotion.durLayout,
              curve: KkfcMotion.easeMove,
              alignment: Alignment.topCenter,
              child: animatedBody,
            ),
        ],
      ),
    );
  }

  Widget _buildTicketCard(KitchenBoardTicket boardTicket) {
    final actionLabel = lane.actionLabelFor(boardTicket.data.status);
    final isQcLane =
        lane == KitchenBoardLane.qcCheck ||
        boardTicket.data.status == KkfcStatus.checking ||
        boardTicket.rawStatus.toUpperCase() == 'FOR_CHECKING' ||
        boardTicket.rawStatus.toUpperCase() == 'CHECKING';
    final isHandover =
        lane == KitchenBoardLane.ready ||
        boardTicket.data.status == KkfcStatus.ready ||
        boardTicket.rawStatus.toUpperCase() == 'READY';
    final isActionEnabled = userRole != null
        ? userRole!.canChangeTicketStatus(
            isQcCheck: isQcLane,
            isHandover: isHandover,
          )
        : (!isQcLane || canPassQc);
    final isLoading = loadingTicketIds.contains(boardTicket.kitchenTicketId);

    return KitchenTicketCard.board(
      key: ValueKey('kitchen-ticket-card-${boardTicket.data.ticketNumber}'),
      ticket: boardTicket.data,
      actionLabel: actionLabel,
      isActionEnabled: isActionEnabled,
      isActionLoading: isLoading,
      onAction: isActionEnabled && onTicketAction != null
          ? () => onTicketAction!(boardTicket)
          : null,
      onDetails: onTicketDetails != null
          ? () => onTicketDetails!(boardTicket)
          : null,
    );
  }
}
