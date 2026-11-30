import 'package:mobile/core/models/brand_models.dart';
import 'package:mobile/features/new_order/data/models/menu_models.dart';

class ReviewBrandGroup {
  const ReviewBrandGroup({required this.brand, required this.lines});

  final AssignedBrand brand;
  final List<CartLine> lines;

  int totalCentavos(MenuChannel channel) =>
      lines.fold(0, (sum, line) => sum + line.totalCentavos(channel));

  int get totalQuantity => lines.fold(0, (sum, line) => sum + line.quantity);
}

AssignedBrand resolveBrandForLine(
  CartLine line,
  List<AssignedBrand> assignedBrands,
  AssignedBrand activeBrand,
) {
  // 1. Direct match by brandId
  if (line.brandId.isNotEmpty) {
    final match = assignedBrands.where((b) => b.id == line.brandId).firstOrNull;
    if (match != null) return match;
  }

  // 2. Direct match by brandName
  if (line.brandName.trim().isNotEmpty) {
    final match = assignedBrands
        .where(
          (b) =>
              b.name.trim().toLowerCase() ==
                  line.brandName.trim().toLowerCase() ||
              b.code.trim().toLowerCase() ==
                  line.brandName.trim().toLowerCase(),
        )
        .firstOrNull;
    if (match != null) return match;
  }

  // 3. Match by item name or category
  final lower = '${line.item.name} ${line.item.category ?? ''}'.toLowerCase();
  for (final b in assignedBrands) {
    if (b.name.isNotEmpty && lower.contains(b.name.toLowerCase())) return b;
    if (b.code.isNotEmpty && lower.contains(b.code.toLowerCase())) return b;
  }

  // 4. Keyword heuristic
  if (lower.contains('gamcheon') ||
      lower.contains('samgyup') ||
      lower.contains('gc')) {
    final gc = assignedBrands
        .where((b) => b.code.toUpperCase() == 'GC')
        .firstOrNull;
    if (gc != null) return gc;
    return const AssignedBrand(id: 'brand-gc', code: 'GC', name: 'Gamcheon');
  }
  if (lower.contains('inasal') ||
      lower.contains('aurelia') ||
      lower.contains('ai')) {
    final ai = assignedBrands
        .where((b) => b.code.toUpperCase() == 'AI')
        .firstOrNull;
    if (ai != null) return ai;
    return const AssignedBrand(
      id: 'brand-ai',
      code: 'AI',
      name: "Aurelia's Inasal",
    );
  }
  if (lower.contains('king') ||
      lower.contains('kafe') ||
      lower.contains('cafe') ||
      lower.contains('kk')) {
    final kk = assignedBrands
        .where((b) => b.code.toUpperCase() == 'KK')
        .firstOrNull;
    if (kk != null) return kk;
    return const AssignedBrand(id: 'brand-kk', code: 'KK', name: 'King Kafe');
  }

  // 5. Fallback to activeBrand or first assignedBrand or synthetic brand
  if (activeBrand.name.trim().isNotEmpty) {
    return activeBrand;
  }
  if (assignedBrands.isNotEmpty) {
    return assignedBrands.first;
  }
  return AssignedBrand(
    id: line.brandId.isNotEmpty ? line.brandId : 'brand-default',
    code: line.brandName.isNotEmpty
        ? (line.brandName.length >= 2
              ? line.brandName.substring(0, 2).toUpperCase()
              : line.brandName.toUpperCase())
        : 'KK',
    name: line.brandName.isNotEmpty ? line.brandName : 'Main Brand',
  );
}

List<ReviewBrandGroup> groupCartLines(
  List<CartLine> lines,
  List<AssignedBrand> assignedBrands,
  AssignedBrand activeBrand,
) {
  final groups = <String, ReviewBrandGroup>{};
  final orderedKeys = <String>[];

  for (final line in lines) {
    final brand = resolveBrandForLine(line, assignedBrands, activeBrand);
    final key = brand.id.isNotEmpty ? brand.id : brand.code;

    if (!groups.containsKey(key)) {
      orderedKeys.add(key);
      groups[key] = ReviewBrandGroup(brand: brand, lines: [line]);
    } else {
      groups[key]!.lines.add(line);
    }
  }

  return [for (final key in orderedKeys) groups[key]!];
}
