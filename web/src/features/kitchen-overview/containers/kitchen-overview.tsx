"use client";

import dynamic from "next/dynamic";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useTodayInManila } from "@/src/features/orders/hooks/useTodayInManila";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { replaceSearchParams } from "@/src/lib/search-params";
import TicketsFilterBar from "../components/organisms/tickets-filter-bar";
import TicketsTable from "../components/organisms/tickets-table";

const TicketDetailModal = dynamic(() => import("../components/organisms/ticket-detail-modal"), { ssr: false });
import { useCoarseNow } from "../hooks/useNow";
import { useDayTickets } from "../hooks/useDayTickets";
import { useHandoffPhotos, useQcHistory, useTicketById } from "../hooks/useTicketDetail";
import { toKitchenTickets } from "../utils/ticket-records";
import { countFlagged, filterTickets, TICKET_STAGES, TICKETS_PAGE_SIZE, type TicketStage } from "../utils/tickets";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

const VALID_STAGES = new Set<TicketStage>(TICKET_STAGES);
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

// Every ticket still on the line, across brands, with the ones that need
// someone flagged in red and sorted to the top: 15 minutes or more in their
// current stage, in rework, or waiting for QC again after failing. Earlier days
// can be looked back on: every ticket from that day, open ones first.
export default function KitchenOverviewPage() {
  const searchParams = useSearchParams();
  // Coarse clock for sorting/threshold bucketing; open row timers tick at 1s inside SinceSent.
  const now = useCoarseNow();
  const todayDate = useTodayInManila();

  // Undefined is today, live from the server's stream; otherwise an earlier day (YYYY-MM-DD).
  const dayParam = searchParams.get("day");
  const day = dayParam && todayDate && DATE_RE.test(dayParam) && dayParam < todayDate ? dayParam : undefined;
  const pastDay = day !== undefined;
  const dayTickets = useDayTickets(day);
  const tickets = toKitchenTickets(dayTickets.data ?? []);

  const [query, setQuery] = useUrlSearch();
  const stageParam = searchParams.get("stage")?.toUpperCase();
  const stage: TicketStage | undefined =
    stageParam && VALID_STAGES.has(stageParam as TicketStage) ? (stageParam as TicketStage) : undefined;
  const ticketParam = searchParams.get("ticket");
  const search = useDebouncedValue(query.trim());

  const [manualViewingId, setManualViewingId] = useState<string | null>(null);
  const [manualOpen, setManualOpen] = useState(false);

  const listedDeepLinkedTicket = ticketParam
    ? tickets.find((ticket) => ticket.id === ticketParam || ticket.number === ticketParam) ?? null
    : null;
  const fallbackTicketId =
    ticketParam && !listedDeepLinkedTicket && !dayTickets.isPending ? ticketParam : null;
  const fallbackTicket = useTicketById(fallbackTicketId);
  const deepLinkedTicket = listedDeepLinkedTicket ?? fallbackTicket.data ?? null;
  const ticketLoading =
    Boolean(ticketParam) &&
    !deepLinkedTicket &&
    (dayTickets.isPending || fallbackTicket.isLoading);
  const ticketError =
    ticketParam && !deepLinkedTicket && !ticketLoading
      ? fallbackTicket.error?.message ??
        (fallbackTicket.data === null ? "This kitchen ticket was cancelled or voided." : null)
      : null;
  const modalOpen = Boolean(ticketParam) || manualOpen;
  const viewing =
    (ticketParam ? deepLinkedTicket : null) ??
    tickets.find((ticket) => ticket.id === manualViewingId) ??
    null;
  const qc = useQcHistory(modalOpen ? viewing : null);
  const photos = useHandoffPhotos(modalOpen ? viewing : null);

  function setDay(next: string | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("day", next);
      else params.delete("day");
    });
  }

  function setStage(next: TicketStage | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("stage", next);
      else params.delete("stage");
    });
  }

  function handleModalOpenChange(open: boolean) {
    setManualOpen(open);
    if (!open) {
      setManualViewingId(null);
      const inUrl =
        Boolean(ticketParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("ticket"));
      if (inUrl) {
        replaceSearchParams(searchParams, (params) => {
          params.delete("ticket");
        });
      }
    }
  }

  // Any filter change returns to page 1.
  const filterKey = `${day ?? todayDate ?? ""}|${stage ?? ""}|${search}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  const rows = now === undefined ? [] : filterTickets(tickets, { search, stage, withHandedOver: pastDay }, now);
  const flagged = now === undefined ? 0 : countFlagged(rows, now);
  const total = rows.length;
  const totalPages = Math.max(1, Math.ceil(total / TICKETS_PAGE_SIZE));
  const currentPage = Math.min(page, totalPages);
  const pageRows = rows.slice((currentPage - 1) * TICKETS_PAGE_SIZE, currentPage * TICKETS_PAGE_SIZE);

  const narrowed = Boolean(query.trim() || stage);
  const onlyHandedOver = stage === "HANDED_OVER" && !query.trim();
  let emptyMessage: React.ReactNode = pastDay ? "No kitchen tickets that day." : "No open tickets. The line is clear.";
  if (narrowed) emptyMessage = "No tickets match these filters.";
  if (onlyHandedOver) emptyMessage = pastDay ? "Nothing was handed over that day." : "Nothing handed over yet today.";
  if (dayTickets.error)
    emptyMessage = (
      <LoadError message={dayTickets.error.message} onRetry={dayTickets.retryToday} retrying={dayTickets.isRefetching} />
    );

  return (
    <section className="motion-safe:animate-page-in">
      <PageTitle>Kitchen overview</PageTitle>

      <TicketsFilterBar
        day={day ?? todayDate}
        today={todayDate}
        // Picking today goes back to the live board.
        onDayChange={(next) => setDay(next && todayDate && next < todayDate ? next : undefined)}
        query={query}
        onQueryChange={setQuery}
        stage={stage}
        onStageChange={setStage}
        resultCount={dayTickets.error ? undefined : total}
        connection={
          dayTickets.streamStatus === "reconnecting" || dayTickets.streamStatus === "disconnected"
            ? dayTickets.streamStatus
            : undefined
        }
        onReconnect={dayTickets.retryToday}
        flaggedCount={flagged}
        onClear={
          narrowed || pastDay
            ? () => {
                setQuery("");
                replaceSearchParams(searchParams, (params) => {
                  params.delete("day");
                  params.delete("stage");
                });
              }
            : undefined
        }
      />

      <TicketsTable
        tickets={pageRows}
        now={now}
        loading={now === undefined || dayTickets.isPending}
        onView={(ticket) => {
          setManualViewingId(ticket.id);
          setManualOpen(true);
          replaceSearchParams(searchParams, (params) => {
            params.set("ticket", ticket.id);
          });
        }}
        emptyMessage={emptyMessage}
        footer={
          total > 0 ? (
            <Pagination
              page={currentPage}
              pageSize={TICKETS_PAGE_SIZE}
              total={total}
              totalPages={totalPages}
              onPageChange={(next) => setPaging({ filterKey, page: next })}
            />
          ) : null
        }
      />

      {viewing || modalOpen ? (
        <TicketDetailModal
          ticket={viewing}
          now={now}
          open={modalOpen}
          onOpenChange={handleModalOpenChange}
          loading={ticketLoading}
          error={ticketError}
          qc={{ data: qc.data, loading: qc.isPending, error: qc.error?.message }}
          photos={{ data: photos.data, loading: photos.isPending, error: photos.error?.message }}
        />
      ) : null}
    </section>
  );
}
