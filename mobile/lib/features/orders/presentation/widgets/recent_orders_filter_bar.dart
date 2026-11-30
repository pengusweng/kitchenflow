import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/features/orders/providers/recent_orders_provider.dart';

/// Search input field and horizontal channel filter chips for Recent Orders.
class RecentOrdersFilterBar extends ConsumerStatefulWidget {
  const RecentOrdersFilterBar({
    super.key,
    this.searchController,
  });

  final TextEditingController? searchController;

  static const channels = [
    'All',
    'Dine In',
    'Takeaway',
    'GrabFood',
    'foodpanda',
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recentOrdersProvider);
    final notifier = ref.read(recentOrdersProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Search Box
        Container(
          color: Colors.transparent,
          padding: const EdgeInsets.fromLTRB(
            KkfcSpace.s16,
            KkfcSpace.s12,
            KkfcSpace.s16,
            KkfcSpace.s8,
          ),
          child: CupertinoSearchTextField(
            controller: _effectiveController,
            onChanged: notifier.setSearchQuery,
            placeholder: 'Search by order #',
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

        // 2. Horizontal Channel Filter Chips
        Container(
          width: double.infinity,
          alignment: Alignment.centerLeft,
          color: Colors.transparent,
          height: 44.0,
          padding: const EdgeInsets.symmetric(horizontal: KkfcSpace.s12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                for (var i = 0;
                    i < RecentOrdersFilterBar.channels.length;
                    i++) ...[
                  if (i > 0) const SizedBox(width: KkfcSpace.s8),
                  Center(
                    child: AnimatedScale(
                      scale:
                          state.channelFilter.toLowerCase() ==
                              RecentOrdersFilterBar.channels[i].toLowerCase()
                          ? 1.03
                          : 1.0,
                      duration: KkfcMotion.durMicro,
                      curve: KkfcMotion.easeOut,
                      child: FilterChip(
                        label: AnimatedDefaultTextStyle(
                          duration: KkfcMotion.durMicro,
                          curve: KkfcMotion.easeOut,
                          style: TextStyle(
                            fontFamily: KkfcFonts.ibmPlexSans,
                            fontSize: KkfcTextSizes.textXs,
                            fontWeight:
                                state.channelFilter.toLowerCase() ==
                                    RecentOrdersFilterBar.channels[i]
                                        .toLowerCase()
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color:
                                state.channelFilter.toLowerCase() ==
                                    RecentOrdersFilterBar.channels[i]
                                        .toLowerCase()
                                ? Colors.white
                                : KkfcColors.ink2,
                          ),
                          child: Text(RecentOrdersFilterBar.channels[i]),
                        ),
                        selected:
                            state.channelFilter.toLowerCase() ==
                            RecentOrdersFilterBar.channels[i].toLowerCase(),
                        showCheckmark: false,
                        backgroundColor: KkfcColors.surfaceSubtle,
                        selectedColor: KkfcColors.shell,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            KkfcRadius.pill,
                          ),
                          side: BorderSide(
                            color:
                                state.channelFilter.toLowerCase() ==
                                    RecentOrdersFilterBar.channels[i]
                                        .toLowerCase()
                                ? KkfcColors.shell
                                : KkfcColors.border,
                            width: 1.0,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: KkfcSpace.s8,
                          vertical: KkfcSpace.s2,
                        ),
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => notifier.setChannelFilter(
                          RecentOrdersFilterBar.channels[i],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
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
