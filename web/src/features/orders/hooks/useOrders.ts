import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { getOrder, getOrderPayment, getOrders, type OrderListFilters } from "../services/orders.service";
import { ORDERS_PAGE_SIZE, toOrderPayment, type OrderSummary } from "../utils/orders";

// One request per page. The previous page stays in `data` (isPlaceholderData)
// until the requested one arrives, so counts and totals don't blank out.
// `enabled` waits for the default date range, which needs the client's clock.
export function useOrders({ page, enabled = true, ...filters }: OrderListFilters & { page: number; enabled?: boolean }) {
  return useQuery({
    queryKey: ["orders", { ...filters, page, limit: ORDERS_PAGE_SIZE }],
    queryFn: () => getOrders({ ...filters, page, limit: ORDERS_PAGE_SIZE }),
    placeholderData: keepPreviousData,
    enabled,
    retry: false,
  });
}

/** Lines and kitchen ticket for the detail modal; fetched only while it is open. */
export function useOrder(order: { id: string } | null, enabled: boolean) {
  return useQuery({
    queryKey: ["order", order?.id],
    queryFn: () => getOrder(order!.id),
    enabled: enabled && order !== null,
    retry: false,
  });
}

/** How a paid or refunded order was paid; fetched only while the modal is open. Unpaid orders have no payment. */
export function useOrderPayment(order: OrderSummary | null, enabled: boolean) {
  return useQuery({
    queryKey: ["order-payment", order?.id],
    queryFn: () => getOrderPayment(order!.id),
    select: (record) => (record ? toOrderPayment(record) : null),
    enabled: enabled && order !== null && order.payment !== "UNPAID",
    retry: false,
  });
}
