"use client";

import dynamic from "next/dynamic";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { replaceSearchParams } from "@/src/lib/search-params";
import AuditFilterBar from "../components/organisms/audit-filter-bar";
import AuditTable from "../components/organisms/audit-table";

const AuditDetailModal = dynamic(() => import("../components/organisms/audit-detail-modal"), { ssr: false });
import { useAuditLog, useAuditLogs } from "../hooks/useAuditLogs";
import { auditOutcomeSchema, type AuditOutcomeFilter } from "../schemas/auditLogSchema";
import { AUDIT_PAGE_SIZE, todayInManila, toAuditEntry, type AuditEntry } from "../utils/audit";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

const VALID_OUTCOME = new Set<string>(auditOutcomeSchema.options);
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export default function AuditHistoryPage() {
  const searchParams = useSearchParams();
  const [query, setQuery] = useUrlSearch();
  const rawOutcome = searchParams.get("outcome")?.toUpperCase();
  const outcome: AuditOutcomeFilter =
    rawOutcome && VALID_OUTCOME.has(rawOutcome) ? (rawOutcome as AuditOutcomeFilter) : "all";
  const rawAction = searchParams.get("action");
  const actions = rawAction
    ? [...new Set(rawAction.split(",").map((code) => code.trim()).filter(Boolean))]
    : [];
  const fromParam = searchParams.get("from");
  const toParam = searchParams.get("to");
  const dates: { from?: string; to?: string } = {
    ...(fromParam && DATE_RE.test(fromParam) ? { from: fromParam } : {}),
    ...(toParam && DATE_RE.test(toParam) ? { to: toParam } : {}),
  };
  const entryParam = searchParams.get("entry");
  const validEntryParam = entryParam && UUID_RE.test(entryParam) ? entryParam : null;
  const search = useDebouncedValue(query.trim());

  function setOutcome(next: AuditOutcomeFilter) {
    replaceSearchParams(searchParams, (params) => {
      if (next === "all") params.delete("outcome");
      else params.set("outcome", next);
    });
  }

  function setActions(next: string[]) {
    replaceSearchParams(searchParams, (params) => {
      if (next.length > 0) params.set("action", next.join(","));
      else params.delete("action");
    });
  }

  function setDates(next: { from?: string; to?: string }) {
    replaceSearchParams(searchParams, (params) => {
      params.delete("from");
      params.delete("to");
      if (next.from) params.set("from", next.from);
      if (next.to) params.set("to", next.to);
    });
  }

  // Kept after closing so the dialog's content doesn't blank out mid-exit.
  const [viewing, setViewing] = useState<AuditEntry | null>(null);
  const [manualOpen, setManualOpen] = useState(false);

  // Any filter change returns to page 1.
  const filterKey = `${outcome}|${actions.join(",")}|${search}|${dates.from ?? ""}|${dates.to ?? ""}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  const { data, error, isPending, isPlaceholderData, refetch, isRefetching } = useAuditLogs({
    page,
    outcome,
    actions,
    search,
    from: dates.from,
    to: dates.to,
  });

  const entries = data?.data.map(toAuditEntry) ?? [];
  const meta = data?.meta;
  const total = meta?.total ?? 0;

  const detailModalOpen = Boolean(entryParam) || manualOpen;
  const linkedRow = entryParam ? (entries.find((entry) => entry.id === entryParam) ?? null) : null;
  const fallbackEntryId = validEntryParam && !linkedRow && viewing?.id !== validEntryParam ? validEntryParam : null;
  const detail = useAuditLog(fallbackEntryId);
  const shown =
    viewing && (!validEntryParam || viewing.id === validEntryParam)
      ? viewing
      : linkedRow ?? (detail.data && detail.data.audit_log_id === validEntryParam ? toAuditEntry(detail.data) : null);
  const detailLoading = Boolean(validEntryParam) && !shown && detail.isLoading;
  const detailError =
    entryParam && !shown && !detailLoading
      ? validEntryParam
        ? (detail.error?.message ?? "Audit entry not found.")
        : "Audit entry not found."
      : undefined;

  function view(entry: AuditEntry) {
    setViewing(entry);
    setManualOpen(true);
    replaceSearchParams(searchParams, (params) => {
      params.set("entry", entry.id);
    });
  }

  function handleDetailOpenChange(open: boolean) {
    if (!open && shown) setViewing(shown);
    setManualOpen(open);
    if (!open) {
      const inUrl =
        Boolean(entryParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("entry"));
      if (inUrl) {
        replaceSearchParams(searchParams, (params) => {
          params.delete("entry");
        });
      }
    }
  }

  const filtered = Boolean(query.trim() || actions.length || dates.from || dates.to || outcome !== "all");

  let emptyMessage: React.ReactNode = filtered ? "No entries match these filters." : "No audit entries yet.";
  if (error) emptyMessage = <LoadError message={error.message} onRetry={() => refetch()} retrying={isRefetching} />;

  return (
    <section className="motion-safe:animate-page-in">
      <PageTitle>Audit history</PageTitle>

      <AuditFilterBar
        query={query}
        onQueryChange={setQuery}
        actions={actions}
        onActionsChange={setActions}
        dates={dates}
        onDatesChange={setDates}
        maxDate={todayInManila()}
        outcome={outcome}
        onOutcomeChange={setOutcome}
        counts={error ? undefined : meta?.counts}
        resultCount={error ? undefined : total}
        onClear={
          filtered
            ? () => {
                setQuery("");
                replaceSearchParams(searchParams, (params) => {
                  for (const key of ["q", "action", "from", "to", "outcome"]) params.delete(key);
                });
              }
            : undefined
        }
      />

      <AuditTable
        entries={entries}
        onView={view}
        loading={isPending}
        refreshing={isPlaceholderData}
        skeletonRows={entries.length || AUDIT_PAGE_SIZE}
        emptyMessage={emptyMessage}
        footer={
          total > 0 ? (
            <Pagination
              page={page}
              pageSize={AUDIT_PAGE_SIZE}
              total={total}
              totalPages={meta?.totalPages ?? 1}
              onPageChange={(next) => setPaging({ filterKey, page: next })}
            />
          ) : null
        }
      />

      {shown || detailModalOpen ? (
        <AuditDetailModal
          entry={shown}
          open={detailModalOpen}
          onOpenChange={handleDetailOpenChange}
          onOpenChangeComplete={(open) => {
            if (!open) setViewing(null);
          }}
          loading={detailLoading}
          loadError={detailError}
        />
      ) : null}
    </section>
  );
}
