import 'package:flutter/foundation.dart';

import 'recent_order_helpers.dart';
import 'recent_order_item.dart';

export 'recent_order_helpers.dart';
export 'recent_order_item.dart';

/// A recent order record mapped from backend `OrderResponseDTO` / `OrderSummaryResponseDTO`.
@immutable
class RecentOrder {
  const RecentOrder({
    required this.id,
    this.brandId = '',
    this.brandName,
    required this.orderCode,
    required this.ticketNumber,
    required this.channel,
    required this.tableOrPickup,
    this.tableReference,
    this.externalOrderReference,
    this.merchantStoreReference,
    required this.tab,
    this.orderStatus = 'CONFIRMED',
    this.ticketStatus,
    required this.statusLabel,
    required this.totalCentavos,
    this.subtotalCentavos,
    this.vatExemptCentavos,
    this.discountAmountCentavos,
    this.discountType,
    this.paymentStatus = 'UNPAID',
    this.notes,
    this.cancellationReason,
    this.confirmedAt,
    this.completedAt,
    this.lastActionAt,
    required this.createdAt,
    required this.items,
    this.hasLoadedDetails = true,
  });

  factory RecentOrder.fromApiJson(Map<String, dynamic> json) {
    final id = json['order_id']?.toString() ?? '';
    final orderCode = json['order_code']?.toString() ?? '';
    final brandMap = json['brand'];
    final brandId =
        json['brand_id']?.toString() ??
        (brandMap is Map ? brandMap['brand_id']?.toString() : null) ??
        '';
    final brandName = brandMap is Map ? brandMap['name']?.toString() : null;

    final rawChannel =
        json['order_channel']?.toString() ??
        json['channel']?.toString() ??
        json['orderChannel']?.toString();
    final channelLabel = formatOrderChannel(rawChannel);
    final rawTableRef = json['table_reference']?.toString().trim();
    final rawExternalRef = json['external_order_reference']?.toString().trim();
    final rawStoreRef = json['merchant_store_reference']?.toString().trim();
    final tableOrPickup = buildTableOrPickup(
      channelLabel: channelLabel,
      tableReference: rawTableRef,
      externalOrderReference: rawExternalRef,
    );

    final orderStatus = json['status']?.toString() ?? 'CONFIRMED';
    final paymentStatus = json['payment_status']?.toString() ?? 'UNPAID';

    final ticketMap = json['kitchen_tickets_order'];
    final String? ticketStatus = ticketMap is Map
        ? ticketMap['status']?.toString()
        : null;
    final String? rawTicketNumber = ticketMap is Map
        ? ticketMap['ticket_number']?.toString()
        : null;
    final ticketNumber =
        (rawTicketNumber != null && rawTicketNumber.trim().isNotEmpty)
        ? rawTicketNumber.trim()
        : (orderCode.startsWith('#') ? orderCode : '#$orderCode');

    final tab = resolveOrderTab(
      orderStatus: orderStatus,
      paymentStatus: paymentStatus,
      ticketStatus: ticketStatus,
    );
    final statusLabel = buildOrderStatusLabel(
      orderStatus: orderStatus,
      ticketStatus: ticketStatus,
    );

    final hasItemsKey =
        json.containsKey('order_items_order') || json.containsKey('lines');
    final rawItems = json['order_items_order'] ?? json['lines'];
    final parsedItems = <RecentOrderItem>[];
    if (rawItems is List) {
      for (final rawItem in rawItems) {
        if (rawItem is Map<String, dynamic>) {
          parsedItems.add(RecentOrderItem.fromApiJson(rawItem));
        } else if (rawItem is Map) {
          parsedItems.add(
            RecentOrderItem.fromApiJson(Map<String, dynamic>.from(rawItem)),
          );
        }
      }
    }

    final computedTotal = parsedItems.fold<int>(
      0,
      (sum, item) => sum + item.totalCentavos,
    );
    final parsedTotal = parsePesoToCentavos(
      json['total'] ?? json['total_amount'] ?? json['totalAmount'],
    );
    final fallbackTotal = parsePesoToCentavos(
      json['subtotal'] ?? json['subtotal_amount'],
    );
    final totalCentavos = parsedTotal > 0
        ? parsedTotal
        : (computedTotal > 0 ? computedTotal : fallbackTotal);

    final discountMap = json['discount_order'] ?? json['discount'];
    final vatExemptCentavos = discountMap is Map
        ? parsePesoToCentavos(
            discountMap['vat_exempt_amount'] ?? discountMap['vatExemptAmount'],
          )
        : null;
    final discountAmountCentavos = discountMap is Map
        ? parsePesoToCentavos(
            discountMap['discount_amount'] ?? discountMap['discountAmount'],
          )
        : null;
    final rawDiscountType = discountMap is Map
        ? (discountMap['discount_type'] ?? discountMap['discountType'])
              ?.toString()
              .trim()
        : null;
    final discountType = (rawDiscountType != null && rawDiscountType.isNotEmpty)
        ? rawDiscountType
        : null;
    final parsedSubtotal = parsePesoToCentavos(
      json['subtotal'] ?? json['subtotal_amount'],
    );
    final subtotalCentavos = parsedSubtotal > 0
        ? parsedSubtotal
        : (computedTotal > 0 ? computedTotal : null);

    final createdAtRaw =
        json['created_at']?.toString() ?? json['order_date']?.toString();
    final createdAt =
        (createdAtRaw != null ? DateTime.tryParse(createdAtRaw) : null) ??
        DateTime.now();

    final confirmedAt = _parseDateTime(
      json['confirmed_at'] ??
          json['confirmedAt'] ??
          json['order_confirmed_at'],
    );
    final completedAt = _parseDateTime(
      json['completed_at'] ?? json['completedAt'],
    );
    final lastActionAt = _latestDateTime([
      confirmedAt,
      completedAt,
      _parseDateTime(json['cancelled_at'] ?? json['cancelledAt']),
      _parseDateTime(json['voided_at'] ?? json['voidedAt']),
      _parseDateTime(json['modified_at'] ?? json['modifiedAt']),
      if (ticketMap is Map) ...[
        _parseDateTime(ticketMap['acknowledged_at']),
        _parseDateTime(ticketMap['preparation_started_at']),
        _parseDateTime(ticketMap['ready_at']),
        _parseDateTime(ticketMap['handed_over_at']),
        _parseDateTime(ticketMap['cancelled_at']),
        _parseDateTime(ticketMap['voided_at']),
        _parseDateTime(ticketMap['modified_at']),
      ],
      if (discountMap is Map) _parseDateTime(discountMap['applied_at']),
    ]);

    final rawNotes = json['notes']?.toString().trim();
    final rawCancelReason = json['cancellation_reason']?.toString().trim();

    return RecentOrder(
      id: id,
      brandId: brandId,
      brandName: brandName,
      orderCode: orderCode,
      ticketNumber: ticketNumber,
      channel: channelLabel,
      tableOrPickup: tableOrPickup,
      tableReference: (rawTableRef != null && rawTableRef.isNotEmpty)
          ? rawTableRef
          : null,
      externalOrderReference:
          (rawExternalRef != null && rawExternalRef.isNotEmpty)
          ? rawExternalRef
          : null,
      merchantStoreReference: (rawStoreRef != null && rawStoreRef.isNotEmpty)
          ? rawStoreRef
          : null,
      tab: tab,
      orderStatus: orderStatus,
      ticketStatus: ticketStatus,
      statusLabel: statusLabel,
      totalCentavos: totalCentavos,
      subtotalCentavos: subtotalCentavos,
      vatExemptCentavos: (vatExemptCentavos != null && vatExemptCentavos > 0)
          ? vatExemptCentavos
          : null,
      discountAmountCentavos: discountAmountCentavos,
      discountType: discountType,
      paymentStatus: paymentStatus,
      notes: (rawNotes != null && rawNotes.isNotEmpty) ? rawNotes : null,
      cancellationReason:
          (rawCancelReason != null && rawCancelReason.isNotEmpty)
          ? rawCancelReason
          : null,
      confirmedAt: confirmedAt,
      completedAt: completedAt,
      lastActionAt: lastActionAt,
      createdAt: createdAt,
      items: parsedItems,
      hasLoadedDetails: hasItemsKey,
    );
  }

  final String id;
  final String brandId;
  final String? brandName;
  final String orderCode;
  final String ticketNumber;
  final String channel;
  final String tableOrPickup;
  final String? tableReference;
  final String? externalOrderReference;
  final String? merchantStoreReference;
  final RecentOrderTab tab;
  final String orderStatus;
  final String? ticketStatus;
  final String statusLabel;
  final int totalCentavos;
  final int? subtotalCentavos;
  final int? vatExemptCentavos;
  final int? discountAmountCentavos;
  final String? discountType;
  final String paymentStatus;
  final String? notes;
  final String? cancellationReason;
  final DateTime? confirmedAt;
  final DateTime? completedAt;
  final DateTime? lastActionAt;
  final DateTime createdAt;
  final List<RecentOrderItem> items;
  final bool hasLoadedDetails;

  /// Timestamp of the most recent action performed on this order or its ticket,
  /// falling back to [confirmedAt] when no later action timestamp is present.
  DateTime? get effectiveLastActionAt => lastActionAt ?? confirmedAt;

  /// Human-readable prefix describing the last action (e.g. 'Preparing at').
  String get lastActionPrefix => buildLastActionPrefix(
    orderStatus: orderStatus,
    ticketStatus: ticketStatus,
    paymentStatus: paymentStatus,
    completedAt: completedAt,
    lastActionAt: effectiveLastActionAt,
  );

  bool get isOpen => tab == RecentOrderTab.open;
  bool get isPaid => paymentStatus.trim().toUpperCase() == 'PAID';
  bool get isUnpaid => paymentStatus.trim().toUpperCase() != 'PAID';
  bool get isClosed => isEligibleForClosed;
  bool get isCancelled =>
      orderStatus.trim().toUpperCase() == 'CANCELLED' ||
      statusLabel.trim().toUpperCase() == 'CANCELLED';
  bool get isVoided =>
      orderStatus.trim().toUpperCase() == 'VOIDED' ||
      statusLabel.trim().toUpperCase() == 'VOIDED' ||
      ticketStatus?.trim().toUpperCase() == 'VOIDED';
  bool get isRefunded => paymentStatus.trim().toUpperCase() == 'REFUNDED';
  bool get isPlatformChannel {
    final normalized = channel.trim().toUpperCase().replaceAll(' ', '_');
    return normalized == 'GRABFOOD' ||
        normalized == 'GRAB_FOOD' ||
        normalized == 'FOODPANDA' ||
        normalized == 'FOOD_PANDA';
  }

  bool get isDraft =>
      orderStatus.trim().toUpperCase() == 'DRAFT' ||
      statusLabel.trim().toUpperCase() == 'DRAFT';
  bool get isConfirmed =>
      orderStatus.trim().toUpperCase() == 'CONFIRMED' || confirmedAt != null;
  bool get isCompleted =>
      orderStatus.trim().toUpperCase() == 'COMPLETED' ||
      statusLabel.trim().toUpperCase() == 'COMPLETED';

  /// Whether this order satisfies backend void requirements (`POST /orders/:orderId/void`):
  /// - Non-platform channel (Dine In or Takeaway; never GrabFood / foodpanda)
  /// - Order status is `DRAFT` or `CONFIRMED`
  /// - Payment status is strictly `UNPAID` (not `PAID` or `REFUNDED`)
  /// - Kitchen ticket (if present) is `QUEUED` or `ACKNOWLEDGED`
  bool get isEligibleForVoid {
    if (isPlatformChannel) return false;

    final normalizedOrder = orderStatus.trim().toUpperCase();
    if (normalizedOrder != 'CONFIRMED' && normalizedOrder != 'DRAFT') {
      return false;
    }

    if (paymentStatus.trim().toUpperCase() != 'UNPAID') {
      return false;
    }

    final normalizedTicket = ticketStatus?.trim().toUpperCase();
    if (normalizedTicket != null && normalizedTicket.isNotEmpty) {
      return normalizedTicket == 'QUEUED' || normalizedTicket == 'ACKNOWLEDGED';
    }

    // Summary rows from GET /orders omit kitchen_tickets_order until hydrated.
    if (!hasLoadedDetails) return false;

    final normalizedLabel = statusLabel.trim().toUpperCase();
    return normalizedLabel == 'CONFIRMED' ||
        normalizedLabel == 'QUEUED' ||
        normalizedLabel == 'ACKNOWLEDGED' ||
        normalizedLabel == 'ACKNOWLEDGED BY KITCHEN' ||
        normalizedLabel == 'DRAFT';
  }

  /// Whether this order satisfies backend cancel requirements (`POST /orders/:orderId/cancel`):
  /// - Order status is `CONFIRMED` or `PREPARING` (not `COMPLETED`, `CANCELLED`, `VOIDED`, or `DRAFT`)
  /// - Kitchen ticket (if present) is not `HANDED_OVER`, `CANCELLED`, or `VOIDED`
  bool get isEligibleForCancel {
    if (isDraft || isCompleted || isCancelled || isVoided) return false;

    final normalizedOrder = orderStatus.trim().toUpperCase();
    if (normalizedOrder != 'CONFIRMED' && normalizedOrder != 'PREPARING') {
      return false;
    }

    final normalizedTicket = ticketStatus?.trim().toUpperCase();
    if (normalizedTicket == 'HANDED_OVER' ||
        normalizedTicket == 'CANCELLED' ||
        normalizedTicket == 'VOIDED') {
      return false;
    }

    return true;
  }

  /// Whether this order is eligible for the Refund Payment action in the POS UI:
  /// - Non-platform channel (Dine In or Takeaway; never GrabFood / foodpanda)
  /// - Order status is `COMPLETED` or `CANCELLED` (not `CONFIRMED`, `PREPARING`, `DRAFT`, or `VOIDED`)
  /// - Payment status is strictly `PAID` (not `UNPAID` and not already `REFUNDED`)
  bool get isEligibleForRefund =>
      !isPlatformChannel && isPaid && (isCompleted || isCancelled);

  /// Whether this order belongs in the "For Payment" tab.
  /// Matches `GET /orders/unpaid/today`: CONFIRMED, PREPARING, or COMPLETED
  /// orders that are strictly UNPAID (never DRAFT, CANCELLED, VOIDED, PAID, or REFUNDED).
  bool get isEligibleForPayment {
    if (isDraft || isCancelled || isVoided) return false;
    if (paymentStatus.trim().toUpperCase() != 'UNPAID') return false;
    final normalized = orderStatus.trim().toUpperCase();
    return normalized == 'CONFIRMED' ||
        normalized == 'PREPARING' ||
        normalized == 'COMPLETED';
  }

  /// Whether this order belongs in the "Closed" tab.
  /// Per business requirement: The close tab shows paid/refunded completed, cancelled, and voided orders.
  bool get isEligibleForClosed =>
      (isCompleted && (isPaid || isRefunded)) || isCancelled || isVoided;

  RecentOrder copyWith({
    String? id,
    String? brandId,
    String? brandName,
    String? orderCode,
    String? ticketNumber,
    String? channel,
    String? tableOrPickup,
    String? tableReference,
    String? externalOrderReference,
    String? merchantStoreReference,
    RecentOrderTab? tab,
    String? orderStatus,
    String? ticketStatus,
    String? statusLabel,
    int? totalCentavos,
    int? subtotalCentavos,
    int? vatExemptCentavos,
    int? discountAmountCentavos,
    String? discountType,
    String? paymentStatus,
    String? notes,
    String? cancellationReason,
    DateTime? confirmedAt,
    DateTime? completedAt,
    DateTime? lastActionAt,
    DateTime? createdAt,
    List<RecentOrderItem>? items,
    bool? hasLoadedDetails,
  }) {
    return RecentOrder(
      id: id ?? this.id,
      brandId: brandId ?? this.brandId,
      brandName: brandName ?? this.brandName,
      orderCode: orderCode ?? this.orderCode,
      ticketNumber: ticketNumber ?? this.ticketNumber,
      channel: channel ?? this.channel,
      tableOrPickup: tableOrPickup ?? this.tableOrPickup,
      tableReference: tableReference ?? this.tableReference,
      externalOrderReference:
          externalOrderReference ?? this.externalOrderReference,
      merchantStoreReference:
          merchantStoreReference ?? this.merchantStoreReference,
      tab: tab ?? this.tab,
      orderStatus: orderStatus ?? this.orderStatus,
      ticketStatus: ticketStatus ?? this.ticketStatus,
      statusLabel: statusLabel ?? this.statusLabel,
      totalCentavos: totalCentavos ?? this.totalCentavos,
      subtotalCentavos: subtotalCentavos ?? this.subtotalCentavos,
      vatExemptCentavos: vatExemptCentavos ?? this.vatExemptCentavos,
      discountAmountCentavos:
          discountAmountCentavos ?? this.discountAmountCentavos,
      discountType: discountType ?? this.discountType,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      notes: notes ?? this.notes,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      confirmedAt: confirmedAt ?? this.confirmedAt,
      completedAt: completedAt ?? this.completedAt,
      lastActionAt: lastActionAt ?? this.lastActionAt,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
      hasLoadedDetails: hasLoadedDetails ?? this.hasLoadedDetails,
    );
  }

  static DateTime? _parseDateTime(Object? raw) {
    final text = raw?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  static DateTime? _latestDateTime(Iterable<DateTime?> candidates) {
    DateTime? latest;
    for (final dt in candidates) {
      if (dt == null) continue;
      if (latest == null || dt.isAfter(latest)) {
        latest = dt;
      }
    }
    return latest;
  }
}
