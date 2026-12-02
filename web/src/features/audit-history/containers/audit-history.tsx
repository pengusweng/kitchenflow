"use client";

import dynamic from "next/dynamic";
import { useState } from "react";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import AuditFilterBar from "../components/organisms/audit-filter-bar";
import AuditTable from "../components/organisms/audit-table";

const AuditDetailModal = dynamic(() => import("../components/organisms/audit-detail-modal"), { ssr: false });
import { useAuditLogs } from "../hooks/useAuditLogs";
import type { AuditOutcomeFilter } from "../schemas/auditLogSchema";
import { AUDIT_PAGE_SIZE, todayInManila, toAuditEntry, type AuditEntry } from "../utils/audit";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

export default function AuditHistoryPage() {
  const [query, setQuery] = useUrlSearch();
  const [outcome, setOutcome] = useState<AuditOutcomeFilter>("all");
  const [actions, setActions] = useState<string[]>([]);
  const [dates, setDates] = useState<{ from?: string; to?: string }>({});
  const search = useDebouncedValue(query.trim());

  // Kept after closing so the dialog's content doesn't blank out mid-exit.
  const [viewing, setViewing] = useState<AuditEntry | null>(null);
  const [modalOpen, setModalOpen] = useState(false);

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
                setActions([]);
                setDates({});
                setOutcome("all");
              }
            : undefined
        }
      />

      <AuditTable
        entries={entries}
        onView={(entry) => {
          setViewing(entry);
          setModalOpen(true);
        }}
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

      {viewing || modalOpen ? (
        <AuditDetailModal entry={viewing} open={modalOpen} onOpenChange={setModalOpen} />
      ) : null}
    </section>
  );
}
