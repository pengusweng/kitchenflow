import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';

/// Loading skeleton that mirrors the exact layout, dimensions, borders, and
/// visual rhythm of [RecentOrderCard].
class RecentOrdersListSkeleton extends StatefulWidget {
  const RecentOrdersListSkeleton({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  State<RecentOrdersListSkeleton> createState() =>
      _RecentOrdersListSkeletonState();
}

class _RecentOrdersListSkeletonState extends State<RecentOrdersListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final Animation<double> _shimmer = Tween<double>(
    begin: 0.35,
    end: 0.90,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.6;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading recent orders',
      child: AnimatedBuilder(
        animation: _shimmer,
        builder: (context, _) {
          return ListView.builder(
            key: const ValueKey('recent-orders-skeleton-list'),
            padding: const EdgeInsets.only(bottom: KkfcSpace.s16),
            itemCount: widget.itemCount,
            itemBuilder: (context, index) {
              return RecentOrderCardSkeleton(
                key: ValueKey('recent-order-skeleton-card-$index'),
                index: index,
                shimmerValue: _shimmer.value,
              );
            },
          );
        },
      ),
    );
  }
}

/// An individual skeleton placeholder card matching [RecentOrderCard].
class RecentOrderCardSkeleton extends StatelessWidget {
  const RecentOrderCardSkeleton({
    super.key,
    required this.index,
    required this.shimmerValue,
  });

  final int index;
  final double shimmerValue;

  @override
  Widget build(BuildContext context) {
    // Realistic organic variation in text placeholder lengths across cards
    final ticketWidths = [84.0, 76.0, 92.0, 80.0, 78.0];
    final channelWidths = [88.0, 110.0, 96.0, 75.0, 92.0];
    final statusWidths = [65.0, 72.0, 58.0, 80.0, 68.0];
    final priceWidths = [74.0, 68.0, 82.0, 70.0, 76.0];

    final ticketWidth = ticketWidths[index % ticketWidths.length];
    final channelWidth = channelWidths[index % channelWidths.length];
    final statusWidth = statusWidths[index % statusWidths.length];
    final priceWidth = priceWidths[index % priceWidths.length];

    final shimmerBarColor = Color.lerp(
      KkfcColors.canvasSunken,
      KkfcColors.border,
      shimmerValue,
    )!;

    final subtleShimmer = Color.lerp(
      KkfcColors.surfaceSubtle,
      KkfcColors.canvasSunken,
      shimmerValue,
    )!;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: KkfcSpace.s12,
        vertical: KkfcSpace.s4,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: KkfcColors.surface,
          borderRadius: BorderRadius.circular(KkfcRadius.md),
          border: Border.all(
            color: KkfcColors.border,
            width: KkfcBorderWidth.thin,
          ),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: KkfcSpace.s16,
          vertical: KkfcSpace.s12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left details: Ticket #, Channel, Status placeholders
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Ticket # placeholder
                  Container(
                    height: 12.0,
                    width: ticketWidth,
                    decoration: BoxDecoration(
                      color: shimmerBarColor,
                      borderRadius: BorderRadius.circular(KkfcRadius.sm / 2),
                    ),
                  ),
                  const SizedBox(height: KkfcSpace.s4),

                  // Channel placeholder
                  Container(
                    height: 16.0,
                    width: channelWidth,
                    decoration: BoxDecoration(
                      color: subtleShimmer,
                      borderRadius: BorderRadius.circular(KkfcRadius.sm / 2),
                    ),
                  ),
                  const SizedBox(height: KkfcSpace.s4),

                  // Status placeholder
                  Container(
                    height: 13.0,
                    width: statusWidth,
                    decoration: BoxDecoration(
                      color: shimmerBarColor,
                      borderRadius: BorderRadius.circular(KkfcRadius.sm / 2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: KkfcSpace.s12),

            // Right details: Total Amount placeholder
            Container(
              height: 16.0,
              width: priceWidth,
              decoration: BoxDecoration(
                color: shimmerBarColor,
                borderRadius: BorderRadius.circular(KkfcRadius.sm / 2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loading skeleton that mirrors the layout of [RecentOrderDetailPane]:
/// hero header, metadata card, line items, and pinned footer.
class RecentOrderDetailSkeleton extends StatefulWidget {
  const RecentOrderDetailSkeleton({super.key, this.onBack, this.onOpenDrawer});

  final VoidCallback? onBack;
  final VoidCallback? onOpenDrawer;

  @override
  State<RecentOrderDetailSkeleton> createState() =>
      _RecentOrderDetailSkeletonState();
}

class _RecentOrderDetailSkeletonState extends State<RecentOrderDetailSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final Animation<double> _shimmer = Tween<double>(
    begin: 0.35,
    end: 0.90,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.6;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading order details',
      child: AnimatedBuilder(
        animation: _shimmer,
        builder: (context, _) {
          final bar = Color.lerp(
            KkfcColors.canvasSunken,
            KkfcColors.border,
            _shimmer.value,
          )!;
          final subtleBar = Color.lerp(
            KkfcColors.surfaceSubtle,
            KkfcColors.canvasSunken,
            _shimmer.value,
          )!;

          return Container(
            key: const ValueKey('recent-order-detail-skeleton'),
            decoration: BoxDecoration(
              color: KkfcColors.surface,
              border: const Border(
                left: BorderSide(color: KkfcColors.divider, width: 1.0),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 16.0,
                  offset: const Offset(-2, 0),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.onOpenDrawer != null || widget.onBack != null) ...[
                  Container(
                    color: KkfcColors.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: KkfcSpace.s12,
                      vertical: KkfcSpace.s8,
                    ),
                    child: Row(
                      children: [
                        if (widget.onOpenDrawer != null)
                          TextButton.icon(
                            onPressed: widget.onOpenDrawer,
                            icon: const Icon(
                              Icons.receipt_long_outlined,
                              color: KkfcColors.ink,
                              size: 20.0,
                            ),
                            label: const Text('Order list'),
                            style: TextButton.styleFrom(
                              foregroundColor: KkfcColors.ink,
                            ),
                          )
                        else if (widget.onBack != null)
                          IconButton(
                            icon: const Icon(
                              Icons.arrow_back,
                              color: KkfcColors.ink,
                            ),
                            onPressed: widget.onBack,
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
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(KkfcSpace.s24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Hero Header
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _bar(
                                    width: 180.0,
                                    height: 26.0,
                                    color: bar,
                                    flexible: true,
                                  ),
                                  const SizedBox(height: KkfcSpace.s8),
                                  _bar(
                                    width: 110.0,
                                    height: 16.0,
                                    color: subtleBar,
                                    flexible: true,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: KkfcSpace.s16),
                            _bar(width: 88.0, height: 26.0, color: bar),
                          ],
                        ),
                        const SizedBox(height: KkfcSpace.s20),

                        // 2. Metadata Card
                        Container(
                          padding: const EdgeInsets.all(KkfcSpace.s16),
                          decoration: BoxDecoration(
                            color: KkfcColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(KkfcRadius.md),
                            border: Border.all(color: KkfcColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Flexible(
                                          child: _bar(
                                            width: 96.0,
                                            height: 14.0,
                                            color: bar,
                                            flexible: true,
                                          ),
                                        ),
                                        const SizedBox(width: KkfcSpace.s8),
                                        _bar(
                                          width: 48.0,
                                          height: 18.0,
                                          color: subtleBar,
                                          radius: KkfcRadius.pill,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: KkfcSpace.s12),
                                  Expanded(
                                    child: _bar(
                                      width: 110.0,
                                      height: 14.0,
                                      color: bar,
                                      flexible: true,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: KkfcSpace.s12),
                              _bar(
                                width: 180.0,
                                height: 13.0,
                                color: subtleBar,
                                flexible: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: KkfcSpace.s24),

                        const Divider(
                          height: 1.0,
                          thickness: KkfcBorderWidth.thin,
                          color: KkfcColors.divider,
                        ),
                        const SizedBox(height: KkfcSpace.s20),

                        // 3. Brand group header + 3 Line Items
                        _bar(
                          width: 96.0,
                          height: 20.0,
                          color: subtleBar,
                          radius: KkfcRadius.pill,
                        ),
                        const SizedBox(height: KkfcSpace.s16),
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(height: KkfcSpace.s16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _bar(
                                      width: i == 1 ? 150.0 : 190.0,
                                      height: 16.0,
                                      color: bar,
                                      flexible: true,
                                    ),
                                    const SizedBox(height: KkfcSpace.s8),
                                    _bar(
                                      width: i == 2 ? 90.0 : 120.0,
                                      height: 12.0,
                                      color: subtleBar,
                                      flexible: true,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: KkfcSpace.s16),
                              _bar(width: 68.0, height: 16.0, color: bar),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // 4. Pinned Bottom Footer
                Container(
                  decoration: const BoxDecoration(
                    color: KkfcColors.surfaceSubtle,
                    border: Border(
                      top: BorderSide(
                        color: KkfcColors.divider,
                        width: KkfcBorderWidth.thin,
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        KkfcSpace.s24,
                        KkfcSpace.s20,
                        KkfcSpace.s24,
                        KkfcSpace.s24,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _bar(width: 56.0, height: 18.0, color: subtleBar),
                          const SizedBox(width: KkfcSpace.s24),
                          _bar(width: 96.0, height: 20.0, color: bar),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _bar({
    required double width,
    required double height,
    required Color color,
    double radius = KkfcRadius.sm / 2,
    bool flexible = false,
  }) {
    final box = Container(
      width: flexible ? double.infinity : width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    if (!flexible) return box;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: box,
    );
  }
}
