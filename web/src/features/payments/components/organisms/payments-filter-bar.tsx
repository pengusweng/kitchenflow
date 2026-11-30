"use client";

import DateRangeField from "@/src/components/ui/molecules/date-range-field";
import SearchField from "@/src/components/ui/molecules/search-field";
import FilterSelect from "@/src/features/orders/components/molecules/filter-select";
import { formatPeso } from "@/src/features/orders/utils/orders";
import { KIND_LABEL, PAYMENT_KINDS, type PaymentKind, type PaymentsSummary } from "../../utils/payments";

const KIND_OPTIONS = PAYMENT_KINDS.map((kind) => ({ value: kind, label: KIND_LABEL[kind] }));

type PaymentsFilterBarProps = {
  query: string;
  onQueryChange: (query: string) => void;
  kind: PaymentKind | undefined;
  onKindChange: (kind: PaymentKind | undefined) => void;
  dates: { from?: string; to?: string };
  onDatesChange: (dates: { from?: string; to?: string }) => void;
  maxDate: string | undefined;
  /** "Today", "Nov 28", "All dates": the period the totals cover. */
  period: string;
  count: number;
  /** Undefined until the first page loads. */
  summary: PaymentsSummary | undefined;
  /** Shown when anything differs from today's unfiltered list. */
  onClear?: () => void;
};

// Same card as the orders, staff and audit filter bars. What to look for
// above; what it adds up to below, so the drawer can be counted against it.
export default function PaymentsFilterBar({
  query,
  onQueryChange,
  kind,
  onKindChange,
  dates,
  onDatesChange,
  maxDate,
  period,
  count,
  summary,
  onClear,
}: PaymentsFilterBarProps) {
  // A breakdown of one method would only repeat the total.
  const parts = summary && summary.parts.length > 1 ? summary.parts : [];

  return (
    <div className="mt-6 flex flex-col gap-3 rounded-xl border border-hairline bg-card p-3 md:px-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-center sm:gap-x-4">
        <SearchField label="Search order, reference, cashier" value={query} onChange={onQueryChange} />
        <div className="flex gap-3 sm:contents">
          <FilterSelect
            label="Filter by method"
            allLabel="All methods"
            options={KIND_OPTIONS}
            value={kind}
            onChange={onKindChange}
            className="sm:w-40"
          />
        </div>
        <DateRangeField value={dates} onChange={onDatesChange} max={maxDate} />
      </div>
      <div className="flex flex-col gap-2 border-t border-hairline pt-3 sm:flex-row sm:items-baseline sm:gap-x-4">
        <div aria-live="polite" className="flex min-w-0 flex-col gap-1 text-sm">
          <p className="text-ink-muted">
            {period}
            {" · "}
            {!summary ? (
              "…"
            ) : count === 0 ? (
              "no payments"
            ) : (
              <>
                <span className="text-base font-semibold text-ink">{formatPeso(summary.amount)}</span> from {count}{" "}
                {count === 1 ? "payment" : "payments"}
              </>
            )}
          </p>
          {parts.length > 0 ? (
            <ul className="flex flex-wrap gap-x-4 gap-y-1 text-ink-muted">
              {parts.map((part) => (
                <li key={part.key} className="whitespace-nowrap">
                  {part.label} <span className="font-semibold text-ink">{formatPeso(part.amount)}</span> ({part.count})
                </li>
              ))}
            </ul>
          ) : null}
        </div>
        {onClear ? (
          <button
            type="button"
            onClick={onClear}
            className="min-h-6 shrink-0 cursor-pointer self-start rounded-md px-1 text-sm font-semibold text-ink underline decoration-hairline underline-offset-4 outline-none hover:decoration-ink focus-visible:ring-2 focus-visible:ring-primary sm:ml-auto sm:self-auto motion-safe:animate-in motion-safe:fade-in-0 motion-safe:duration-200"
          >
            Clear filters
          </button>
        ) : null}
      </div>
    </div>
  );
}
