"use client";

import dynamic from "next/dynamic";
import { CircleAlert, RotateCcw } from "lucide-react";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useTodayInManila } from "@/src/features/orders/hooks/useTodayInManila";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";
import { replaceSearchParams } from "@/src/lib/search-params";
import { nextSort } from "@/src/lib/table-sort";
import PaymentsFilterBar from "../components/organisms/payments-filter-bar";
import PaymentsTable from "../components/organisms/payments-table";

const PaymentDetailModal = dynamic(() => import("../components/organisms/payment-detail-modal"), { ssr: false });
import { usePaidOrder, usePayment, usePayments } from "../hooks/usePayments";
import {
  PAYMENT_FILTER_STATUSES,
  PAYMENT_KINDS,
  PAYMENTS_PAGE_SIZE,
  toPayment,
  toSummary,
  type Payment,
  type PaymentFilterStatus,
  type PaymentKind,
  type PaymentSort,
  type PaymentSortField,
} from "../utils/payments";

const VALID_KIND = new Set<string>(PAYMENT_KINDS);
const VALID_STATUS = new Set<string>(PAYMENT_FILTER_STATUSES);
const VALID_SORT = new Set<string>(["paid_at", "amount", "payment_method"]);
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const DAY = new Intl.DateTimeFormat("en-PH", { month: "short", day: "numeric", timeZone: "UTC" });
function dayLabel(iso: string) {
  return DAY.format(new Date(`${iso}T00:00:00Z`));
}

/** The period the list and its totals cover, in words. */
function periodLabel(dates: { from?: string; to?: string }, today: string | undefined) {
  const { from, to } = dates;
  if (!from && !to) return "All dates";
  if (from && from === to) return from === today ? "Today" : dayLabel(from);
  if (from && to) return `${dayLabel(from)} – ${dayLabel(to)}`;
  return from ? `Since ${dayLabel(from)}` : `Until ${dayLabel(to!)}`;
}

function parseSort(raw: string | null): PaymentSort {
  const [by, order] = raw?.split(":") ?? [];
  if (!by || !VALID_SORT.has(by) || (order !== "asc" && order !== "desc")) return null;
  return { by: by as PaymentSortField, order };
}

export default function PaymentsPage() {
  const searchParams = useSearchParams();
  const today = useTodayInManila();

  // Everything lives in the URL, so a refresh or Back keeps the supervisor's place.
  const [query, setQuery] = useUrlSearch();
  const search = useDebouncedValue(query.trim());

  const rawKind = searchParams.get("method")?.toUpperCase();
  const kind = rawKind && VALID_KIND.has(rawKind) ? (rawKind as PaymentKind) : undefined;
  const rawStatus = searchParams.get("status")?.toUpperCase();
  const status = rawStatus && VALID_STATUS.has(rawStatus) ? (rawStatus as PaymentFilterStatus) : undefined;
  const sort = parseSort(searchParams.get("sort"));

  // Reconciling is a today job, so no dates in the URL means today;
  // ?dates=all is the explicit "every day" choice.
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
  const singleDay = Boolean(dates.from && dates.from === dates.to);
  const datesAreDefault = !hasExplicit && !allDates;

  function setKind(next: PaymentKind | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("method", next.toLowerCase());
      else params.delete("method");
    });
  }

  function setStatus(next: PaymentFilterStatus | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("status", next.toLowerCase());
      else params.delete("status");
    });
  }

  function setSort(next: PaymentSort) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("sort", `${next.by}:${next.order}`);
      else params.delete("sort");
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

  const paymentParam = searchParams.get("payment");
  const validPaymentParam = paymentParam && UUID_RE.test(paymentParam) ? paymentParam : null;

  // Kept after closing so the dialog's content doesn't blank out mid-exit.
  const [viewing, setViewing] = useState<Payment | null>(null);
  const [manualOpen, setManualOpen] = useState(false);

  // Any filter or sort change returns to page 1.
  const filterKey = `${kind ?? ""}|${status ?? ""}|${search}|${dates.from ?? ""}|${dates.to ?? ""}|${sort ? `${sort.by}:${sort.order}` : ""}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  const { data, error, isPending, isPlaceholderData, refetch, isRefetching } = usePayments({
    page,
    search,
    kind,
    status,
    from: dates.from,
    to: dates.to,
    sort,
    enabled: datesReady,
  });

  const payments = data?.data.map(toPayment) ?? [];
  const meta = data?.meta;
  const total = meta?.total ?? 0;

  const detailModalOpen = Boolean(paymentParam) || manualOpen;
  const linkedRow = paymentParam ? (payments.find((payment) => payment.id === paymentParam) ?? null) : null;
  const fallbackPaymentId = validPaymentParam && !linkedRow && viewing?.id !== validPaymentParam ? validPaymentParam : null;
  const detail = usePayment(fallbackPaymentId);
  const shown =
    viewing && (!validPaymentParam || viewing.id === validPaymentParam)
      ? viewing
      : linkedRow ?? (detail.data && detail.data.payment_id === validPaymentParam ? toPayment(detail.data) : null);
  const order = usePaidOrder(shown?.orderId ?? null, detailModalOpen);
  const detailLoading = Boolean(validPaymentParam) && !shown && detail.isLoading;
  const detailError =
    paymentParam && !shown && !detailLoading
      ? validPaymentParam
        ? (detail.error?.message ?? "Payment not found.")
        : "Payment not found."
      : undefined;

  function view(payment: Payment) {
    setViewing(payment);
    setManualOpen(true);
    replaceSearchParams(searchParams, (params) => {
      params.set("payment", payment.id);
    });
  }

  function handleDetailOpenChange(open: boolean) {
    if (!open && shown) setViewing(shown);
    setManualOpen(open);
    if (!open) {
      const inUrl =
        Boolean(paymentParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("payment"));
      if (inUrl) {
        replaceSearchParams(searchParams, (params) => {
          params.delete("payment");
        });
      }
    }
  }
  const changed = Boolean(query.trim() || kind || status || sort || !datesAreDefault);
  const filtered = Boolean(query.trim() || kind || status);

  let emptyMessage: React.ReactNode = filtered
    ? "No payments match these filters."
    : singleDay && dates.from === today
      ? "No payments yet today."
      : "No payments in this period.";
  if (error) {
    emptyMessage = (
      <span role="alert" className="inline-flex flex-wrap items-center justify-center gap-x-3 gap-y-2 text-danger-ink dark:text-destructive">
        <span className="inline-flex items-center gap-2">
          <CircleAlert aria-hidden="true" className="size-4 shrink-0" />
          {error.message}
        </span>
        <button
          type="button"
          onClick={() => refetch()}
          disabled={isRefetching}
          className="inline-flex h-8 cursor-pointer items-center gap-1.5 rounded-md border border-hairline bg-card px-3 font-semibold text-ink outline-none hover:bg-ink/6 focus-visible:ring-2 focus-visible:ring-primary disabled:cursor-wait disabled:opacity-60"
        >
          <RotateCcw aria-hidden="true" className="size-3.5" />
          Try again
        </button>
      </span>
    );
  }

  return (
    <section className="motion-safe:animate-page-in">
      <PageTitle>Payments</PageTitle>

      <PaymentsFilterBar
        query={query}
        onQueryChange={setQuery}
        kind={kind}
        onKindChange={setKind}
        status={status}
        onStatusChange={setStatus}
        dates={dates}
        onDatesChange={setDates}
        maxDate={today}
        period={periodLabel(dates, today)}
        count={total}
        summary={meta && !error ? toSummary(meta.summary, kind) : undefined}
        onClear={
          changed
            ? () => {
                setQuery("");
                replaceSearchParams(searchParams, (params) => {
                  for (const key of ["q", "method", "status", "sort", "from", "to", "dates"]) params.delete(key);
                });
              }
            : undefined
        }
      />

      <PaymentsTable
        payments={error ? [] : payments}
        singleDay={singleDay}
        today={today}
        sort={sort}
        onSort={(by) => setSort(nextSort(sort, by))}
        onView={view}
        loading={isPending && !error}
        refreshing={isPlaceholderData}
        skeletonRows={payments.length || PAYMENTS_PAGE_SIZE}
        emptyMessage={emptyMessage}
        footer={
          total > 0 && !error ? (
            <Pagination
              page={page}
              pageSize={PAYMENTS_PAGE_SIZE}
              total={total}
              totalPages={meta?.totalPages ?? 1}
              onPageChange={(next) => setPaging({ filterKey, page: next })}
            />
          ) : null
        }
      />

      {shown || detailModalOpen ? (
        <PaymentDetailModal
          payment={shown}
          order={order.data ?? null}
          error={order.error?.message ?? null}
          loading={detailLoading}
          loadError={detailError}
          onRetry={() => order.refetch()}
          open={detailModalOpen}
          onOpenChange={handleDetailOpenChange}
          onOpenChangeComplete={(open) => {
            if (!open) setViewing(null);
          }}
        />
      ) : null}
    </section>
  );
}
