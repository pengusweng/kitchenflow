"use client";

import { AlertTriangle, ArrowLeft, X } from "lucide-react";
import { useRef, useState } from "react";
import { flushSync } from "react-dom";
import { Button } from "@/components/ui/button";
import { Dialog, DialogClose, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import ViewButton from "@/src/components/ui/atoms/view-button";
import DetailRow from "@/src/components/ui/molecules/detail-row";
import { CHANNEL_LABEL } from "@/src/features/orders/utils/orders";
import { useNow } from "../../hooks/useNow";
import {
  elapsedMs,
  flagReason,
  formatElapsed,
  hasQcHistory,
  LATE_MIN,
  qcSummary,
  showsHandoffPhotos,
  STAGE_LABEL,
  stageStartedAt,
  timesWord,
  totalElapsedMs,
  type FlagReason,
  type KitchenTicket,
  type Loadable,
  type QcAttempt,
} from "../../utils/tickets";
import StageBadge from "../atoms/stage-badge";
import HandoffPhotos from "../molecules/handoff-photos";
import QcHistory from "../molecules/qc-history";
import SinceSent from "../molecules/since-sent";
import TicketTimeline from "../molecules/ticket-timeline";
import PhotoViewer from "./photo-viewer";

type TicketDetailModalProps = {
  ticket: KitchenTicket | null;
  now: number | undefined;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  /** True while a deep-linked ticket is still being fetched. */
  loading?: boolean;
  /** Error message if a deep-linked ticket could not be loaded. */
  error?: string | null;
  /** The open ticket's QC checks, first one first. */
  qc: Loadable<QcAttempt[]>;
  /** Signed URLs of its handoff photos. */
  photos: Loadable<string[]>;
};

// DESIGN.md › Elevation: dialogs get Shadow 3. Shadows vanish on the dark
// surface, so dark mode swaps it for a hairline edge instead of stacking both.
const SURFACE =
  "shadow-[0_8px_24px_rgba(25,41,62,0.14),0_2px_8px_rgba(25,41,62,0.08)] dark:shadow-none dark:ring-1 dark:ring-hairline";

// Why it's red, and what that means for whoever reads it.
function flagMessage(reason: FlagReason, ticket: KitchenTicket, now: number) {
  switch (reason) {
    case "late":
      return {
        // Only the ticking figures are tabular; the face gives the period a figure's width too.
        title: (
          <>
            In stage <span className="tabular-nums">{formatElapsed(elapsedMs(ticket, now))}</span>.
          </>
        ),
        body: `It passed the ${LATE_MIN}-minute mark for this stage (${STAGE_LABEL[ticket.stage]}).`,
      };
    case "rework":
      return { title: "In rework.", body: "QC sent it back to the cook to fix before checking it again." };
    case "recheck":
      return {
        title: "Waiting for a QC recheck.",
        body: `It has failed QC ${timesWord(ticket.qcFailureCount)} and is back in line to be checked.`,
      };
  }
}

/** Quiet 1-second leaf for cumulative order time once a ticket has moved past Queued. */
function LiveTotalElapsed({ ticket, fallbackNow }: { ticket: KitchenTicket; fallbackNow: number }) {
  const liveNow = useNow();
  return (
    <span className="text-xs text-ink-muted tabular-nums slashed-zero">
      Total since order sent: {formatElapsed(totalElapsedMs(ticket, liveNow ?? fallbackNow))}
    </span>
  );
}

export default function TicketDetailModal({
  ticket,
  now,
  open,
  onOpenChange,
  loading = false,
  error = null,
  qc,
  photos,
}: TicketDetailModalProps) {
  const reason = ticket && now !== undefined ? flagReason(ticket, now) : null;
  const flag = reason && ticket && now !== undefined ? flagMessage(reason, ticket, now) : null;
  // Which handoff photo is open full size, tied to the ticket so another ticket starts with it closed.
  const [viewing, setViewing] = useState<{ ticketId: string; index: number } | null>(null);
  const photoIndex = ticket && viewing?.ticketId === ticket.id ? viewing.index : null;

  // The QC history replaces the ticket details inside the same modal. Tied to
  // the ticket, and reset whenever the modal opens, so it always opens on details.
  const [qcFor, setQcFor] = useState<string | null>(null);
  const [wasOpen, setWasOpen] = useState(open);
  if (open !== wasOpen) {
    setWasOpen(open);
    if (open) setQcFor(null);
  }
  const showQc = ticket !== null && qcFor === ticket.id;
  const backRef = useRef<HTMLButtonElement>(null);
  const qcRowRef = useRef<HTMLSpanElement>(null);
  // Focus follows the swap: into the history on the way in, back to its button
  // on the way out. The swap commits synchronously so focus lands before the
  // dialog notices the focused button is gone and pulls focus to the popup.
  const openQc = (id: string) => {
    flushSync(() => setQcFor(id));
    backRef.current?.focus();
  };
  const closeQc = () => {
    flushSync(() => setQcFor(null));
    qcRowRef.current?.querySelector("button")?.focus();
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        showCloseButton={false}
        className={`flex max-h-[calc(100dvh-2rem)] flex-col gap-0 overflow-hidden rounded-xl bg-card p-0 text-ink ring-0 sm:max-w-xl ${SURFACE}`}
      >
        <DialogHeader className="flex-row items-start justify-between gap-4 border-b border-hairline py-4 pr-3 pl-6">
          {ticket ? (
            <div className="flex min-w-0 flex-col gap-1">
              <DialogTitle className="text-lg leading-snug font-semibold text-ink tabular-nums slashed-zero">
                Ticket {ticket.number}
              </DialogTitle>
              <p className="flex flex-wrap items-center gap-x-2 text-sm text-ink-muted">
                <span className="tabular-nums slashed-zero">Order {ticket.orderCode}</span>
                {/* Each dot travels with what follows it, so a wrap never strands one at a line's end. */}
                <span className="inline-flex items-center gap-2">
                  <span aria-hidden="true">·</span>
                  {CHANNEL_LABEL[ticket.channel]}
                </span>
              </p>
            </div>
          ) : (
            <DialogTitle className="text-lg leading-snug font-semibold text-ink">
              {loading ? "Loading ticket…" : "Kitchen ticket"}
            </DialogTitle>
          )}
          <DialogClose
            render={
              <Button variant="ghost" size="icon-lg" className="-mt-1 size-10 shrink-0 text-ink-muted hover:text-ink" />
            }
          >
            <X aria-hidden="true" className="size-5" />
            <span className="sr-only">Close</span>
          </DialogClose>
        </DialogHeader>

        {ticket && now !== undefined && showQc ? (
          <div key="qc" className="overflow-y-auto overscroll-contain px-6 pt-3 pb-6">
            <button
              ref={backRef}
              type="button"
              onClick={closeQc}
              className="-ml-2 inline-flex h-8 cursor-pointer items-center gap-1.5 rounded-md px-2 text-sm font-semibold text-ink-muted transition-colors outline-none hover:bg-ink/6 hover:text-ink focus-visible:ring-2 focus-visible:ring-primary"
            >
              <ArrowLeft aria-hidden="true" className="size-4" strokeWidth={2.25} />
              Ticket details
            </button>
            <section aria-labelledby="qc-history-heading" className="mt-3">
              <h3 id="qc-history-heading" className="text-base font-semibold text-ink">
                QC history
              </h3>
              {qc.data ? <p className="mt-0.5 text-sm text-ink-muted">{qcSummary(qc.data, ticket?.qcFailureCount)}</p> : null}
              <div className="mt-3 border-t border-hairline pt-3">
                {qc.data ? (
                  <QcHistory ticket={ticket} attempts={qc.data} now={now} />
                ) : (
                  <p className={`text-sm ${qc.error ? "text-danger-ink" : "text-ink-muted"}`}>
                    {qc.error ?? "Loading the QC history…"}
                  </p>
                )}
              </div>
            </section>
          </div>
        ) : ticket && now !== undefined ? (
          <div key="details" className="overflow-y-auto overscroll-contain px-6 pt-4 pb-6">
            {flag ? (
              <p className="mb-4 flex items-start gap-2.5 rounded-lg border border-[#ecb4ad] bg-[#fbebe9] px-3 py-2.5 text-sm leading-5 text-danger-ink dark:border-[oklch(0.68_0.17_27/0.4)] dark:bg-[oklch(0.68_0.17_27/0.14)]">
                <AlertTriangle aria-hidden="true" className="mt-0.5 size-4 shrink-0" strokeWidth={2.25} />
                <span>
                  <span className="font-semibold">{flag.title}</span> {flag.body}
                </span>
              </p>
            ) : null}

            {/* The header or the notice already separates the first row. */}
            <dl className="[&>div:first-child]:border-t-0 [&>div:first-child]:pt-1">
              <DetailRow label="Stage">
                <StageBadge ticket={ticket} />
              </DetailRow>
              <DetailRow label={ticket.handedOverAt ? "Order to handover" : "Time in stage"}>
                <div className="flex flex-col gap-1">
                  <SinceSent ticket={ticket} now={now} className="max-w-72" />
                  {!ticket.handedOverAt && stageStartedAt(ticket) !== ticket.orderSentAt ? (
                    <LiveTotalElapsed ticket={ticket} fallbackNow={now} />
                  ) : null}
                </div>
              </DetailRow>
              {hasQcHistory(ticket) ? (
                <DetailRow label="QC">
                  <span ref={qcRowRef} className="flex items-center justify-between gap-3">
                    {qc.data ? (
                      <span className={ticket.qcFailureCount > 0 ? "text-danger-ink" : undefined}>
                        {qcSummary(qc.data, ticket?.qcFailureCount)}
                      </span>
                    ) : (
                      <span className={qc.error ? "text-danger-ink" : "text-ink-muted"}>{qc.error ?? "Loading…"}</span>
                    )}
                    {qc.data && qc.data.length > 0 ? (
                      <span className="-my-1.5 -mr-1.5 shrink-0">
                        <ViewButton label="View QC history" text="History" onClick={() => openQc(ticket.id)} />
                      </span>
                    ) : null}
                  </span>
                </DetailRow>
              ) : null}
            </dl>

            <TicketTimeline ticket={ticket} flagged={reason !== null} />

            {showsHandoffPhotos(ticket) ? (
              <HandoffPhotos
                ticket={ticket}
                photos={photos}
                onOpen={(index) => setViewing({ ticketId: ticket.id, index })}
              />
            ) : null}

            <section aria-labelledby="ticket-items-heading" className="mt-5">
              <h3 id="ticket-items-heading" className="border-b border-hairline pb-2 text-sm font-semibold text-ink">
                Items
                <span className="ml-2 font-normal text-ink-muted tabular-nums">
                  {ticket.items.reduce((sum, item) => sum + item.quantity, 0)}
                </span>
              </h3>
              <ul>
                {ticket.items.map((item) => (
                  <li key={item.id} className="flex gap-3 border-t border-hairline py-2.5 first:border-t-0">
                    <span className="w-7 shrink-0 text-sm font-semibold text-ink tabular-nums">{item.quantity}×</span>
                    <span className="flex min-w-0 flex-col gap-0.5">
                      <span className="text-sm font-semibold text-ink">{item.name}</span>
                      {item.modifiers.length > 0 ? (
                        <span className="text-sm text-ink-muted">{item.modifiers.join(" · ")}</span>
                      ) : null}
                      {item.notes ? <span className="text-sm text-ink">Note: {item.notes}</span> : null}
                    </span>
                  </li>
                ))}
              </ul>
            </section>
          </div>
        ) : (
          <div className="px-6 py-6 text-sm">
            {loading || (ticket !== null && now === undefined) ? (
              <p className="text-ink-muted" role="status">
                Loading kitchen ticket…
              </p>
            ) : (
              <p className={error ? "text-danger-ink" : "text-ink-muted"} role={error ? "alert" : undefined}>
                {error ?? "Kitchen ticket not found."}
              </p>
            )}
          </div>
        )}

        {ticket ? (
          <PhotoViewer
            photos={photos.data ?? []}
            index={photoIndex}
            onIndexChange={(index) => setViewing(index === null ? null : { ticketId: ticket.id, index })}
            subject={`Ticket ${ticket.number}`}
          />
        ) : null}
      </DialogContent>
    </Dialog>
  );
}
