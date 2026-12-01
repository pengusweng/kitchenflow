import 'package:flutter/foundation.dart';

import 'recent_order_helpers.dart';

/// A single item line inside a [RecentOrder].
@immutable
class RecentOrderItem {
  const RecentOrderItem({
    this.id = '',
    this.menuItemId = '',
    this.brandId,
    this.brandCode,
    this.brandName,
    required this.name,
    required this.quantity,
    required this.unitPriceCentavos,
    this.modifierPriceCentavos = 0,
    this.modifiers = const [],
    this.notes = const [],
  });

  factory RecentOrderItem.fromApiJson(Map<String, dynamic> json) {
    final id =
        json['order_item_id']?.toString() ??
        json['id']?.toString() ??
        json['line_id']?.toString() ??
        '';
    final menuItemId =
        json['menu_item_id']?.toString() ??
        json['menuItemId']?.toString() ??
        '';

    final menuItemMap = json['menu_item'];
    final rawBrand =
        json['brand'] ?? (menuItemMap is Map ? menuItemMap['brand'] : null);
    final brandMap = rawBrand is Map
        ? Map<String, dynamic>.from(rawBrand)
        : null;
    final brandId =
        json['brand_id']?.toString() ??
        (menuItemMap is Map ? menuItemMap['brand_id']?.toString() : null) ??
        brandMap?['brand_id']?.toString() ??
        brandMap?['id']?.toString();
    final brandCode =
        json['brand_code']?.toString() ?? brandMap?['code']?.toString();
    final brandName =
        json['brand_name']?.toString() ?? brandMap?['name']?.toString();

    final rawName =
        json['item_name']?.toString() ??
        json['name']?.toString() ??
        (menuItemMap is Map ? menuItemMap['name']?.toString() : null);
    final name = (rawName != null && rawName.trim().isNotEmpty)
        ? rawName.trim()
        : 'Item';

    final quantity = (json['quantity'] as num?)?.toInt() ?? 1;

    final unitPriceCentavos = parsePesoToCentavos(
      json['unit_price'] ??
          json['unitPrice'] ??
          json['price'] ??
          (menuItemMap is Map ? menuItemMap['base_price'] : null),
    );

    final parsedModifiers = <String>[];
    var parsedModifierPriceCentavos = 0;

    final rawModifiers =
        json['order_item_modifiers_order_item'] ??
        json['order_item_modifiers'] ??
        json['orderItemModifiers'] ??
        json['modifiers'] ??
        json['selected_modifiers'];

    if (rawModifiers is List) {
      for (final rawMod in rawModifiers) {
        if (rawMod is Map) {
          final modMap = Map<String, dynamic>.from(rawMod);
          final modifierDetail = modMap['modifier'];
          final modName =
              modMap['modifier_name']?.toString() ??
              modMap['name']?.toString() ??
              (modifierDetail is Map
                  ? modifierDetail['name']?.toString()
                  : null);

          final modPrice = parsePesoToCentavos(
            modMap['additional_price'] ??
                modMap['additionalPrice'] ??
                modMap['price'] ??
                (modifierDetail is Map
                    ? modifierDetail['additional_price']
                    : null),
          );

          if (modName != null && modName.trim().isNotEmpty) {
            parsedModifiers.add(modName.trim());
          }
          parsedModifierPriceCentavos += modPrice;
        } else if (rawMod is String && rawMod.trim().isNotEmpty) {
          parsedModifiers.add(rawMod.trim());
        }
      }
    }

    final parsedNotes = <String>[];
    final rawNotes = json['notes'] ?? json['special_instructions'];
    if (rawNotes is List) {
      for (final n in rawNotes) {
        if (n != null && n.toString().trim().isNotEmpty) {
          parsedNotes.add(n.toString().trim());
        }
      }
    } else if (rawNotes is String && rawNotes.trim().isNotEmpty) {
      parsedNotes.add(rawNotes.trim());
    }

    return RecentOrderItem(
      id: id,
      menuItemId: menuItemId,
      brandId: brandId?.trim().isNotEmpty == true ? brandId!.trim() : null,
      brandCode: brandCode?.trim().isNotEmpty == true
          ? brandCode!.trim()
          : null,
      brandName: brandName?.trim().isNotEmpty == true
          ? brandName!.trim()
          : null,
      name: name,
      quantity: quantity,
      unitPriceCentavos: unitPriceCentavos,
      modifierPriceCentavos: parsedModifierPriceCentavos,
      modifiers: parsedModifiers,
      notes: parsedNotes,
    );
  }

  final String id;
  final String menuItemId;
  final String? brandId;
  final String? brandCode;
  final String? brandName;
  final String name;
  final int quantity;
  final int unitPriceCentavos;
  final int modifierPriceCentavos;
  final List<String> modifiers;
  final List<String> notes;

  int get totalCentavos =>
      (unitPriceCentavos + modifierPriceCentavos) * quantity;

  RecentOrderItem copyWith({
    String? id,
    String? menuItemId,
    String? brandId,
    String? brandCode,
    String? brandName,
    String? name,
    int? quantity,
    int? unitPriceCentavos,
    int? modifierPriceCentavos,
    List<String>? modifiers,
    List<String>? notes,
  }) {
    return RecentOrderItem(
      id: id ?? this.id,
      menuItemId: menuItemId ?? this.menuItemId,
      brandId: brandId ?? this.brandId,
      brandCode: brandCode ?? this.brandCode,
      brandName: brandName ?? this.brandName,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unitPriceCentavos: unitPriceCentavos ?? this.unitPriceCentavos,
      modifierPriceCentavos:
          modifierPriceCentavos ?? this.modifierPriceCentavos,
      modifiers: modifiers ?? this.modifiers,
      notes: notes ?? this.notes,
    );
  }
}
