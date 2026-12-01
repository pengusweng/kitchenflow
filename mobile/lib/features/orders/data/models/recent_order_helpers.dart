/// Active tab on the Recent Orders screen: Open, For Payment, or Closed.
/// The Open tab is default and first.
enum RecentOrderTab {
  open('Open'),
  forPayment('For Payment'),
  closed('Closed');

  const RecentOrderTab(this.label);
  final String label;
}

/// Parses a decimal currency value (String or num, in pesos) into integer centavos.
int parsePesoToCentavos(Object? raw) {
  if (raw == null) return 0;
  if (raw is int) return raw * 100;
  if (raw is double) return (raw * 100).round();
  if (raw is String) {
    final parsed = double.tryParse(raw.trim());
    if (parsed != null) return (parsed * 100).round();
  }
  return 0;
}

/// Maps backend `OrderChannel` enum values to POS display labels.
String formatOrderChannel(String? rawChannel) {
  return switch (rawChannel?.trim().toUpperCase()) {
    'DINE_IN' || 'DINE-IN' || 'DINEIN' || 'DINE IN' => 'Dine In',
    'TAKEAWAY' || 'TAKE_AWAY' || 'TAKE AWAY' => 'Takeaway',
    'GRABFOOD' || 'GRAB_FOOD' || 'GRAB FOOD' => 'GrabFood',
    'FOODPANDA' || 'FOOD_PANDA' || 'FOOD PANDA' => 'foodpanda',
    _ =>
      (rawChannel != null && rawChannel.trim().isNotEmpty)
          ? rawChannel.trim()
          : 'Takeaway',
  };
}

/// Maps POS channel filter labels to backend `OrderChannel` enum values.
String? toApiOrderChannel(String? channelLabel) {
  return switch (channelLabel?.trim().toLowerCase()) {
    'dine in' || 'dine-in' || 'dine_in' => 'DINE_IN',
    'takeaway' => 'TAKEAWAY',
    'grabfood' => 'GRABFOOD',
    'foodpanda' => 'FOODPANDA',
    _ => null,
  };
}

/// Determines which tab an order belongs to from backend `status`,
/// optional kitchen ticket `status`, and `payment_status`.
/// The Closed tab only shows paid completed and unpaid/paid cancelled orders.
RecentOrderTab resolveOrderTab({
  required String orderStatus,
  required String paymentStatus,
  String? ticketStatus,
}) {
  final normalizedOrder = orderStatus.trim().toUpperCase();
  final normalizedTicket = ticketStatus?.trim().toUpperCase();
  final normalizedPayment = paymentStatus.trim().toUpperCase();
  final isPaidOrRefunded =
      normalizedPayment == 'PAID' || normalizedPayment == 'REFUNDED';

  final isCancelled =
      normalizedOrder == 'CANCELLED' || normalizedTicket == 'CANCELLED';
  final isVoided =
      normalizedOrder == 'VOIDED' || normalizedTicket == 'VOIDED';
  final isCompleted =
      normalizedOrder == 'COMPLETED' || normalizedTicket == 'HANDED_OVER';

  // The Closed tab shows paid/refunded completed, cancelled, and voided orders
  if (isCancelled || isVoided || (isCompleted && isPaidOrRefunded)) {
    return RecentOrderTab.closed;
  }

  // Unpaid completed orders belong in For Payment
  if (isCompleted && !isPaidOrRefunded) {
    return RecentOrderTab.forPayment;
  }

  return RecentOrderTab.open;
}

/// Builds a human-readable status label from backend order and kitchen ticket statuses.
String buildOrderStatusLabel({
  required String orderStatus,
  String? ticketStatus,
}) {
  final normalizedOrder = orderStatus.trim().toUpperCase();
  final normalizedTicket = ticketStatus?.trim().toUpperCase();

  if (normalizedOrder == 'CANCELLED' || normalizedTicket == 'CANCELLED') {
    return 'Cancelled';
  }
  if (normalizedOrder == 'VOIDED' || normalizedTicket == 'VOIDED') {
    return 'Voided';
  }
  if (normalizedOrder == 'COMPLETED' || normalizedTicket == 'HANDED_OVER') {
    return 'Completed';
  }
  if (normalizedTicket == 'READY') {
    return 'Ready for handover';
  }
  if (normalizedTicket == 'FOR_CHECKING' || normalizedTicket == 'CHECKING') {
    return 'Quality check';
  }
  if (normalizedTicket == 'REWORKING') {
    return 'Reworking in kitchen';
  }
  if (normalizedOrder == 'PREPARING' || normalizedTicket == 'PREPARING') {
    return 'Preparing in kitchen';
  }
  if (normalizedTicket == 'ACKNOWLEDGED') {
    return 'Acknowledged by kitchen';
  }
  if (normalizedOrder == 'CONFIRMED' || normalizedTicket == 'QUEUED') {
    return 'Confirmed';
  }
  if (normalizedOrder == 'DRAFT') {
    return 'Draft';
  }

  return orderStatus;
}

/// Builds a contextual prefix for the last action timestamp on an order
/// (e.g. 'Confirmed at', 'Preparing at', 'Completed at', 'Voided at').
String buildLastActionPrefix({
  required String orderStatus,
  String? ticketStatus,
  String? paymentStatus,
  DateTime? completedAt,
  DateTime? lastActionAt,
}) {
  final normalizedOrder = orderStatus.trim().toUpperCase();
  final normalizedTicket = ticketStatus?.trim().toUpperCase();
  final normalizedPayment = paymentStatus?.trim().toUpperCase();

  if (normalizedOrder == 'VOIDED' || normalizedTicket == 'VOIDED') {
    return 'Voided at';
  }
  if (normalizedOrder == 'CANCELLED' || normalizedTicket == 'CANCELLED') {
    return 'Cancelled at';
  }
  if (normalizedPayment == 'REFUNDED') {
    return 'Refunded at';
  }
  if (normalizedOrder == 'COMPLETED' || normalizedTicket == 'HANDED_OVER') {
    if (normalizedPayment == 'PAID' &&
        completedAt != null &&
        lastActionAt != null &&
        lastActionAt.isAfter(completedAt.add(const Duration(seconds: 2)))) {
      return 'Paid at';
    }
    return 'Completed at';
  }
  if (normalizedTicket == 'READY') {
    return 'Ready at';
  }
  if (normalizedTicket == 'FOR_CHECKING' || normalizedTicket == 'CHECKING') {
    return 'In quality check at';
  }
  if (normalizedTicket == 'REWORKING') {
    return 'Reworking at';
  }
  if (normalizedOrder == 'PREPARING' || normalizedTicket == 'PREPARING') {
    return 'Preparing at';
  }
  if (normalizedTicket == 'ACKNOWLEDGED') {
    return 'Acknowledged at';
  }
  if (normalizedOrder == 'CONFIRMED' || normalizedTicket == 'QUEUED') {
    return 'Confirmed at';
  }
  return 'Updated at';
}

/// Formats the subtitle showing table number, pickup, or platform reference.
String buildTableOrPickup({
  required String channelLabel,
  String? tableReference,
  String? externalOrderReference,
}) {
  final trimmedTable = tableReference?.trim();
  final trimmedExternal = externalOrderReference?.trim();

  if (trimmedTable != null && trimmedTable.isNotEmpty) {
    return trimmedTable.toLowerCase().startsWith('table')
        ? trimmedTable
        : 'Table $trimmedTable';
  }

  if (trimmedExternal != null && trimmedExternal.isNotEmpty) {
    return '#$trimmedExternal';
  }

  return channelLabel;
}

/// Formats a [DateTime] into a friendly time string (e.g. '10:30 AM').
String formatTime(DateTime dt) {
  final local = dt.toLocal();
  final hour = local.hour;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = hour >= 12 ? 'PM' : 'AM';
  final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
  return '$displayHour:$minute $period';
}

/// Formats a [DateTime] into 'MMM d, yyyy · h:mm a' (e.g. 'Nov 30, 2026 · 10:30 AM').
String formatConfirmedAt(DateTime dt) {
  final local = dt.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final month = months[local.month - 1];
  final day = local.day;
  final year = local.year;
  return '$month $day, $year · ${formatTime(local)}';
}
