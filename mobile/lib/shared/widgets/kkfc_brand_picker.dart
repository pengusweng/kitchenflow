import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_selector/choose_menu_modal.dart';
import 'package:mobile/features/new_order/presentation/widgets/menu_selector/current_menu_card.dart';
import 'package:mobile/features/new_order/providers/brand_providers.dart';
import 'package:mobile/features/new_order/providers/menu_providers.dart';

/// Shared brand/provider picker widget extracted from the Menu screen.
///
/// Displays the active brand in a compact [CurrentMenuCard] and opens the
/// brand-only [ChooseMenuModal] ("Choose provider") on tap, updating
/// [activeBrandProvider] when a different brand is chosen.
class KkfcBrandPicker extends ConsumerWidget {
  const KkfcBrandPicker({super.key, this.compact = true});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeBrand = ref.watch(activeBrandProvider);
    final assignedBrands = ref.watch(assignedBrandsProvider);
    final selectedChannel = ref.watch(menuChannelProvider);

    return CurrentMenuCard(
      brand: activeBrand,
      channel: selectedChannel,
      showChannel: false,
      compact: compact,
      onTap: () async {
        final result = await showChooseMenuModal(
          context,
          brands: assignedBrands,
          currentBrand: activeBrand,
          currentChannel: selectedChannel,
          showChannels: false,
        );
        if (result == null ||
            result.brand.id == activeBrand.id ||
            (result.brand.code.isNotEmpty &&
                result.brand.code.toUpperCase() ==
                    activeBrand.code.toUpperCase())) {
          return;
        }
        if (!context.mounted) return;

        ref.read(activeBrandProvider.notifier).select(result.brand);
      },
    );
  }
}
