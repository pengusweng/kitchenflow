import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { getPaidOrder, getPayment, getPayments, type PaymentListFilters } from "../services/payments.service";
import { PAYMENTS_PAGE_SIZE, toPaidOrder } from "../utils/payments";

// One request per page. The previous page stays in `data` (isPlaceholderData)
// until the requested one arrives, so the totals and rows don't blank out.
// `enabled` waits for the default date range, which needs the client's clock.
export function usePayments({ page, enabled = true, ...filters }: PaymentListFilters & { page: number; enabled?: boolean }) {
  return useQuery({
    queryKey: ["payments", { ...filters, page, limit: PAYMENTS_PAGE_SIZE }],
    queryFn: () => getPayments({ ...filters, page, limit: PAYMENTS_PAGE_SIZE }),
    placeholderData: keepPreviousData,
    enabled,
    retry: false,
  });
}

/** One payment by ID, for deep-linking ?payment=<uuid>. */
export function usePayment(paymentId: string | null) {
  return useQuery({
    queryKey: ["payment", paymentId],
    queryFn: () => getPayment(paymentId!),
    enabled: paymentId !== null,
    retry: false,
  });
}

/** The order behind a payment, for the detail modal; fetched only while it is open. */
export function usePaidOrder(orderId: string | null, enabled: boolean) {
  return useQuery({
    queryKey: ["paid-order", orderId],
    queryFn: () => getPaidOrder(orderId!),
    select: toPaidOrder,
    enabled: enabled && orderId !== null,
    retry: false,
  });
}
