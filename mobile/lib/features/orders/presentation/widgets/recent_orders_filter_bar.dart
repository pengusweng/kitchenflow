import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/orders/data/models/recent_order.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';

enum _SmartFilterKind { channel, payment, status, reset }

@immutable
class _SmartFilterSelection {
  const _SmartFilterSelection(this.kind, [this.value = 'All']);

  final _SmartFilterKind kind;
  final String value;
}

/// Search input field paired with a contextual smart filter dropdown icon
/// (Channel, Payment, and tab-aware Status) for the Orders screen.
class RecentOrdersFilterBar extends ConsumerStatefulWidget {
  const RecentOrdersFilterBar({super.key, this.searchController});

  final TextEditingController? searchController;

  static const channels = [
    'All',
    'Dine In',
    'Takeaway',
    'GrabFood',
    'foodpanda',
  ];

  static const openPaymentOptions = ['All', 'Unpaid', 'Paid', 'Out of window'];
  static const closedPaymentOptions = ['All', 'Paid', 'Unpaid', 'Refunded'];

  static const openStatusOptions = [
    'All',
    'Confirmed',
    'Preparing',
    'Ready',
    'Completed',
  ];
  static const closedStatusOptions = [
    'All',
    'Completed',
    'Cancelled',
    'Voided',
  ];

  @override
  ConsumerState<RecentOrdersFilterBar> createState() =>
      _RecentOrdersFilterBarState();
}

class _RecentOrdersFilterBarState extends ConsumerState<RecentOrdersFilterBar> {
  TextEditingController? _internalController;
  TextEditingController get _effectiveController =>
      widget.searchController ??
      (_internalController ??= TextEditingController());

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  List<PopupMenuEntry<_SmartFilterSelection>> _buildMenuItems(
    RecentOrdersState state,
  ) {
    final isClosed = state.selectedTab == RecentOrderTab.closed;
    final paymentOptions = isClosed
        ? RecentOrdersFilterBar.closedPaymentOptions
        : RecentOrdersFilterBar.openPaymentOptions;
    final statusOptions = isClosed
        ? RecentOrdersFilterBar.closedStatusOptions
        : RecentOrdersFilterBar.openStatusOptions;

    PopupMenuItem<_SmartFilterSelection> sectionHeader(String title) {
      return PopupMenuItem<_SmartFilterSelection>(
        enabled: false,
        height: 28.0,
        padding: const EdgeInsets.fromLTRB(14.0, 6.0, 14.0, 2.0),
        child: Text(
          title,
          style: const TextStyle(
            fontFamily: KkfcFonts.ibmPlexSans,
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: KkfcColors.ink3,
          ),
        ),
      );
    }

    PopupMenuItem<_SmartFilterSelection> optionItem({
      required _SmartFilterKind kind,
      required String value,
      required bool selected,
    }) {
      return PopupMenuItem<_SmartFilterSelection>(
        key: ValueKey('orders-filter-${kind.name}-${value.toLowerCase()}'),
        value: _SmartFilterSelection(kind, value),
        height: 38.0,
        padding: const EdgeInsets.symmetric(horizontal: 14.0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontFamily: KkfcFonts.ibmPlexSans,
                  fontSize: KkfcTextSizes.textSm,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? KkfcColors.ink : KkfcColors.ink2,
                ),
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_rounded,
                size: 16.0,
                color: KkfcColors.action,
              ),
          ],
        ),
      );
    }

    return [
      sectionHeader('CHANNEL'),
      for (final ch in RecentOrdersFilterBar.channels)
        optionItem(
          kind: _SmartFilterKind.channel,
          value: ch,
          selected: state.channelFilter.toLowerCase() == ch.toLowerCase(),
        ),
      const PopupMenuDivider(height: 10.0),
      sectionHeader('PAYMENT'),
      for (final p in paymentOptions)
        optionItem(
          kind: _SmartFilterKind.payment,
          value: p,
          selected: state.paymentFilter.toLowerCase() == p.toLowerCase(),
        ),
      const PopupMenuDivider(height: 10.0),
      sectionHeader('STATUS'),
      for (final s in statusOptions)
        optionItem(
          kind: _SmartFilterKind.status,
          value: s,
          selected: state.statusFilter.toLowerCase() == s.toLowerCase(),
        ),
      if (state.activeFilterCount > 0) ...[
        const PopupMenuDivider(height: 10.0),
        const PopupMenuItem<_SmartFilterSelection>(
          key: ValueKey('orders-filter-reset'),
          value: _SmartFilterSelection(_SmartFilterKind.reset),
          height: 40.0,
          padding: EdgeInsets.symmetric(horizontal: 14.0),
          child: Row(
            children: [
              Icon(
                Icons.restart_alt_rounded,
                size: 16.0,
                color: KkfcColors.actionInk,
              ),
              SizedBox(width: 8.0),
              Flexible(
                child: Text(
                  'Reset all filters',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textSm,
                    fontWeight: FontWeight.w700,
                    color: KkfcColors.actionInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  void _onSelected(
    RecentOrdersNotifier notifier,
    _SmartFilterSelection selection,
  ) {
    HapticFeedback.selectionClick();
    switch (selection.kind) {
      case _SmartFilterKind.channel:
        notifier.setChannelFilter(selection.value);
      case _SmartFilterKind.payment:
        notifier.setPaymentFilter(selection.value);
      case _SmartFilterKind.status:
        notifier.setStatusFilter(selection.value);
      case _SmartFilterKind.reset:
        notifier.clearFilters();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recentOrdersProvider);
    final notifier = ref.read(recentOrdersProvider.notifier);
    final activeCount = state.activeFilterCount;
    final hasActiveFilters = activeCount > 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Search Box + Smart Filter Dropdown Icon
        Container(
          color: Colors.transparent,
          padding: EdgeInsets.fromLTRB(
            KkfcSpace.s16,
            KkfcSpace.s12,
            KkfcSpace.s16,
            hasActiveFilters ? KkfcSpace.s8 : KkfcSpace.s12,
          ),
          child: Row(
            children: [
              Expanded(
                child: CupertinoSearchTextField(
                  controller: _effectiveController,
                  onChanged: notifier.setSearchQuery,
                  placeholder: 'Search order #, table, or reference',
                  placeholderStyle: const TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textMd,
                    color: KkfcColors.ink3,
                  ),
                  style: const TextStyle(
                    fontFamily: KkfcFonts.ibmPlexSans,
                    fontSize: KkfcTextSizes.textMd,
                    color: KkfcColors.ink,
                  ),
                  backgroundColor: KkfcColors.surface,
                  borderRadius: BorderRadius.circular(KkfcRadius.md),
                  padding: const EdgeInsets.symmetric(
                    horizontal: KkfcSpace.s12,
                    vertical: KkfcSpace.s12,
                  ),
                  itemColor: KkfcColors.ink3,
                  itemSize: 20.0,
                ),
              ),
              const SizedBox(width: KkfcSpace.s8),
              PopupMenuButton<_SmartFilterSelection>(
                key: const ValueKey('orders-smart-filter-button'),
                tooltip: 'Filter orders',
                position: PopupMenuPosition.under,
                offset: const Offset(0, 6),
                constraints: const BoxConstraints(
                  minWidth: 210.0,
                  maxWidth: 250.0,
                  maxHeight: 380.0,
                ),
                color: KkfcColors.surface,
                surfaceTintColor: Colors.transparent,
                elevation: 6,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(KkfcRadius.md),
                  side: const BorderSide(color: KkfcColors.border, width: 1.0),
                ),
                onSelected: (sel) => _onSelected(notifier, sel),
                itemBuilder: (_) => _buildMenuItems(state),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: KkfcMotion.durMicro,
                      curve: KkfcMotion.easeOut,
                      width: 44.0,
                      height: 44.0,
                      decoration: BoxDecoration(
                        color: hasActiveFilters
                            ? KkfcColors.shell
                            : KkfcColors.surface,
                        borderRadius: BorderRadius.circular(KkfcRadius.md),
                        border: Border.all(
                          color: hasActiveFilters
                              ? KkfcColors.shell
                              : KkfcColors.border,
                          width: 1.0,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.tune_rounded,
                        size: 20.0,
                        color: hasActiveFilters
                            ? Colors.white
                            : KkfcColors.ink2,
                      ),
                    ),
                    if (hasActiveFilters)
                      Positioned(
                        top: -4.0,
                        right: -4.0,
                        child: Container(
                          key: const ValueKey('orders-smart-filter-badge'),
                          constraints: const BoxConstraints(
                            minWidth: 18.0,
                            minHeight: 18.0,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          decoration: BoxDecoration(
                            color: KkfcColors.action,
                            borderRadius: BorderRadius.circular(
                              KkfcRadius.pill,
                            ),
                            border: Border.all(
                              color: KkfcColors.canvas,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$activeCount',
                            style: const TextStyle(
                              fontFamily: KkfcFonts.ibmPlexSans,
                              fontSize: 10.0,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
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

        // 2. Active Filter Summary Pills (only shown when 1+ filters are active)
        if (hasActiveFilters)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              KkfcSpace.s16,
              0.0,
              KkfcSpace.s16,
              KkfcSpace.s12,
            ),
            child: Wrap(
              spacing: KkfcSpace.s8,
              runSpacing: KkfcSpace.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (state.channelFilter != 'All')
                  _ActiveFilterPill(
                    label: state.channelFilter,
                    onRemove: () => notifier.setChannelFilter('All'),
                  ),
                if (state.paymentFilter != 'All')
                  _ActiveFilterPill(
                    label: state.paymentFilter,
                    onRemove: () => notifier.setPaymentFilter('All'),
                  ),
                if (state.statusFilter != 'All')
                  _ActiveFilterPill(
                    label: state.statusFilter,
                    onRemove: () => notifier.setStatusFilter('All'),
                  ),
                InkWell(
                  key: const ValueKey('orders-active-filters-clear'),
                  onTap: notifier.clearFilters,
                  borderRadius: BorderRadius.circular(KkfcRadius.sm),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 4.0,
                      vertical: 2.0,
                    ),
                    child: Text(
                      'Clear',
                      style: TextStyle(
                        fontFamily: KkfcFonts.ibmPlexSans,
                        fontSize: KkfcTextSizes.textXs,
                        fontWeight: FontWeight.w700,
                        color: KkfcColors.actionInk,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

        const Divider(
          height: 1.0,
          thickness: KkfcBorderWidth.thin,
          color: KkfcColors.divider,
        ),
      ],
    );
  }
}

class _ActiveFilterPill extends StatelessWidget {
  const _ActiveFilterPill({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10.0, 4.0, 6.0, 4.0),
      decoration: BoxDecoration(
        color: KkfcColors.shell,
        borderRadius: BorderRadius.circular(KkfcRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: KkfcFonts.ibmPlexSans,
              fontSize: KkfcTextSizes.textXs,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 4.0),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(
              Icons.close_rounded,
              size: 14.0,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}
