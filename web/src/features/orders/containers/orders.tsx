"use client";

import dynamic from "next/dynamic";
import { useRouter, useSearchParams } from "next/navigation";
import { useState } from "react";
import { flushSync } from "react-dom";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";
import { replaceSearchParams } from "@/src/lib/search-params";
import OrdersFilterBar from "../components/organisms/orders-filter-bar";
import OrdersTable from "../components/organisms/orders-table";

const OrderDetailModal = dynamic(() => import("../components/organisms/order-detail-modal"), { ssr: false });
import { todayInManila } from "@/src/features/audit-history/utils/audit";
import { kitchenHref } from "@/src/features/dashboard/utils/workspace";
import { useOrder, useOrderPayment, useOrders } from "../hooks/useOrders";
import { useTodayInManila } from "../hooks/useTodayInManila";
import {
  ORDERS_PAGE_SIZE,
  toOrderDetail,
  toOrderSummary,
  type OrderStatusFilter,
  type OrderSummary,
  type PaymentStatus,
} from "../utils/orders";
import LoadError from "@/src/components/ui/molecules/load-error";

const VALID_STATUS = new Set<OrderStatusFilter>([
  "all",
  "DRAFT",
  "CONFIRMED",
  "PREPARING",
  "COMPLETED",
  "CANCELLED",
  "VOIDED",
]);
const VALID_PAYMENT = new Set<PaymentStatus>(["PAID", "UNPAID", "REFUNDED"]);
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export default function OrdersPage() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const [query, setQuery] = useUrlSearch();
  const search = useDebouncedValue(query.trim());
  const today = useTodayInManila();

  const rawStatus = searchParams.get("status")?.toUpperCase();
  const status: OrderStatusFilter = rawStatus && VALID_STATUS.has(rawStatus as OrderStatusFilter) ? (rawStatus as OrderStatusFilter) : "all";
  const rawPayment = searchParams.get("payment")?.toUpperCase();
  const payment: PaymentStatus | undefined = rawPayment && VALID_PAYMENT.has(rawPayment as PaymentStatus) ? (rawPayment as PaymentStatus) : undefined;
  // Like Payments: no dates in the URL means today; ?dates=all is the explicit "every day".
  const allDates = searchParams.get("dates") === "all";
  const fromParam = searchParams.get("from");
  const toParam = searchParams.get("to");
  const explicit = {
    ...(fromParam && DATE_RE.test(fromParam) ? { from: fromParam } : {}),
    ...(toParam && DATE_RE.test(toParam) ? { to: toParam } : {}),
  };
  const hasExplicit = Boolean(explicit.from || explicit.to);
  const dates: { from?: string; to?: string } =
    hasExplicit || allDates ? explicit : today ? { from: today, to: today } : {};
  const datesReady = hasExplicit || allDates || today !== undefined;

  function setStatus(next: OrderStatusFilter) {
    replaceSearchParams(searchParams, (params) => {
      if (next === "all") params.delete("status");
      else params.set("status", next);
    });
  }

  function setPayment(next: PaymentStatus | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("payment", next);
      else params.delete("payment");
    });
  }

  function setDates(next: { from?: string; to?: string }) {
    replaceSearchParams(searchParams, (params) => {
      params.delete("from");
      params.delete("to");
      params.delete("dates");
      if (next.from) params.set("from", next.from);
      if (next.to) params.set("to", next.to);
      if (!next.from && !next.to) params.set("dates", "all");
    });
  }

  const orderParam = searchParams.get("order");
  const validOrderParam = orderParam && UUID_RE.test(orderParam) ? orderParam : null;

  // Kept after closing so the dialog's content doesn't blank out mid-exit.
  const [viewing, setViewing] = useState<OrderSummary | null>(null);
  const [manualOpen, setManualOpen] = useState(false);

  // Any filter change returns to page 1.
  const filterKey = `${status}|${payment ?? ""}|${search}|${dates.from ?? ""}|${dates.to ?? ""}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  const { data, error, isPending, isPlaceholderData, refetch, isRefetching } = useOrders({
    page,
    status: status === "all" ? undefined : status,
    search,
    payment,
    from: dates.from,
    to: dates.to,
    enabled: datesReady,
  });

  const orders = data?.data.map(toOrderSummary) ?? [];
  const meta = data?.meta;
  const total = meta?.total ?? 0;

  const detailModalOpen = Boolean(orderParam) || manualOpen;
  const targetOrderId = validOrderParam ?? viewing?.id ?? null;
  const detail = useOrder(targetOrderId ? { id: targetOrderId } : null, detailModalOpen);
  const linkedRow = orderParam ? (orders.find((order) => order.id === orderParam) ?? null) : null;
  const shownSummary =
    viewing && (!validOrderParam || viewing.id === validOrderParam)
      ? viewing
      : linkedRow ?? (detail.data && detail.data.order_id === validOrderParam ? toOrderSummary(detail.data) : null);
  const shownDetail =
    shownSummary && detail.data && detail.data.order_id === shownSummary.id
      ? toOrderDetail(shownSummary, detail.data)
      : null;
  const viewingPayment = useOrderPayment(shownSummary, detailModalOpen);
  const detailLoading = Boolean(validOrderParam) && !shownSummary && detail.isLoading;
  const detailError =
    orderParam && !shownSummary && !detailLoading
      ? validOrderParam
        ? (detail.error?.message ?? "Order not found.")
        : "Order not found."
      : null;

  function view(order: OrderSummary) {
    setViewing(order);
    setManualOpen(true);
    replaceSearchParams(searchParams, (params) => {
      params.set("order", order.id);
    });
  }

  function handleDetailOpenChange(open: boolean) {
    if (!open && shownSummary) setViewing(shownSummary);
    setManualOpen(open);
    if (!open) {
      const inUrl =
        Boolean(orderParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("order"));
      if (inUrl) {
        replaceSearchParams(searchParams, (params) => {
          params.delete("order");
        });
      }
    }
  }
  const filtered = Boolean(query.trim() || payment || status !== "all");
  const changed = filtered || hasExplicit || allDates;

  let emptyMessage: React.ReactNode = filtered
    ? "No orders match these filters."
    : !hasExplicit && !allDates
      ? "No orders yet today."
      : "No orders in this period.";
  if (error) emptyMessage = <LoadError message={error.message} onRetry={() => refetch()} retrying={isRefetching} />;

  return (
    <section className="motion-safe:animate-page-in">
      <PageTitle>Orders</PageTitle>

      <OrdersFilterBar
        query={query}
        onQueryChange={setQuery}
        payment={payment}
        onPaymentChange={setPayment}
        dates={dates}
        onDatesChange={setDates}
        maxDate={today}
        status={status}
        onStatusChange={setStatus}
        counts={error ? undefined : meta?.counts}
        resultCount={error ? undefined : total}
        onClear={
          changed
            ? () => {
                setQuery("");
                replaceSearchParams(searchParams, (params) => {
                  for (const key of ["q", "payment", "from", "to", "dates", "status"]) params.delete(key);
                });
              }
            : undefined
        }
      />

      <OrdersTable
        orders={orders}
        onView={view}
        loading={isPending && !error}
        refreshing={isPlaceholderData}
        skeletonRows={orders.length || ORDERS_PAGE_SIZE}
        emptyMessage={emptyMessage}
        footer={
          total > 0 ? (
            <Pagination
              page={page}
              pageSize={ORDERS_PAGE_SIZE}
              total={total}
              totalPages={meta?.totalPages ?? 1}
              onPageChange={(next) => setPaging({ filterKey, page: next })}
            />
          ) : null
        }
      />

      {shownSummary || detailModalOpen ? (
        <OrderDetailModal
          order={shownSummary}
          detail={shownDetail}
          error={detail.error?.message ?? null}
          loading={detailLoading}
          loadError={detailError}
          payment={viewingPayment.data ?? null}
          open={detailModalOpen}
          onOpenChange={handleDetailOpenChange}
          onOpenChangeComplete={(open) => {
            if (!open) setViewing(null);
          }}
          onOpenTicket={(ticket, orderDetail) => {
            flushSync(() => {
              setViewing(null);
              setManualOpen(false);
            });
            const sentAt = new Date(orderDetail.confirmedAt ?? orderDetail.placedAt);
            const ticketDay = Number.isNaN(sentAt.getTime()) ? undefined : todayInManila(sentAt);
            const day = ticketDay && today && ticketDay < today ? ticketDay : undefined;
            router.push(kitchenHref({ day, ticketId: ticket.id }));
          }}
        />
      ) : null}
    </section>
  );
}
