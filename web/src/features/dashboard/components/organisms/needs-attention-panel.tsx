import { AlertTriangle, CheckCircle2, Clock, RotateCcw } from "lucide-react";
import type { ReactNode } from "react";
import { cn } from "cn";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import ElapsedBar from "@/src/features/kitchen-overview/components/atoms/elapsed-bar";
import type { KitchenStreamStatus } from "@/src/features/kitchen-overview/hooks/useDayTickets";
import { useNow } from "@/src/features/kitchen-overview/hooks/useNow";
import {
  ageTone,
  elapsedMs,
  formatElapsed,
  STAGE_LABEL,
  type FlagReason,
  type KitchenTicket,
} from "@/src/features/kitchen-overview/utils/tickets";
import { CHANNEL_LABEL } from "@/src/features/orders/utils/orders";
import WorkspaceLink from "../atoms/workspace-link";
import KitchenPanelError from "../molecules/kitchen-panel-error";
import { kitchenHref, type FlaggedTicketItem, type OpenTicketItem } from "../../utils/workspace";

/** Flagged rows shown before "View N more"; past this the board is the better view. */
const MAX_FLAGGED = 6;
/** Rows in the whole panel, flagged plus longest-running, so it matches the side column's height. */
const MAX_ROWS = 9;

const CONDITIONS = {
  rework: { icon: RotateCcw, tone: "text-danger-ink" },
  recheck: { icon: AlertTriangle, tone: "text-primary-ink" },
  late: { icon: Clock, tone: "text-danger-ink" },
} satisfies Record<FlagReason, { icon: typeof Clock; tone: string }>;

/**
 * The ticket's clock, as a bar toward 20 minutes and as text. A 1-second leaf,
 * so the ticking never re-renders the rest of the workspace.
 */
function LiveTimer({ ticket, fallbackMs, flagged }: { ticket: KitchenTicket; fallbackMs: number; flagged: boolean }) {
  const now = useNow();
  const ms = now === undefined ? fallbackMs : elapsedMs(ticket, now);
  return (
    <span className="flex items-center gap-3">
      <ElapsedBar ms={ms} tone={ageTone(ms)} flagged={flagged} className="hidden w-full sm:flex" />
      <span className="min-w-[6ch] text-right text-xs text-ink-muted tabular-nums">{formatElapsed(ms)}</span>
    </span>
  );
}

/** One ticket: what it is on the left, its clock, then the way into it. */
function TicketRow({
  ticket,
  status,
  ms,
  flagged,
  day,
}: {
  ticket: KitchenTicket;
  /** The flag reason, or the ticket's stage when it isn't flagged. */
  status: ReactNode;
  ms: number;
  flagged: boolean;
  day?: string;
}) {
  const itemCount = ticket.items.reduce((sum, item) => sum + item.quantity, 0);
  return (
    <li className="grid grid-cols-[minmax(0,1fr)_auto_auto] items-center gap-x-3 py-2.5 sm:grid-cols-[minmax(0,1fr)_minmax(7rem,14rem)_auto]">
      <div className="min-w-0 space-y-0.5">
        <p className="flex flex-wrap items-baseline gap-x-2 text-sm text-ink">
          <span className="font-semibold tabular-nums">#{ticket.number}</span>
          <span className="font-medium [overflow-wrap:anywhere]">{ticket.orderCode}</span>
        </p>
        <p className="flex flex-wrap items-center gap-x-2 gap-y-0.5 text-xs text-ink-muted">
          {status}
          <span>
            {itemCount} {itemCount === 1 ? "item" : "items"} · {CHANNEL_LABEL[ticket.channel]}
          </span>
        </p>
      </div>
      <LiveTimer ticket={ticket} fallbackMs={ms} flagged={flagged} />
      <WorkspaceLink
        label={`Inspect ticket ${ticket.number}`}
        href={kitchenHref({ day, ticketId: ticket.id })}
        className="-mr-2 font-semibold text-ink"
      >
        Inspect
      </WorkspaceLink>
    </li>
  );
}

type NeedsAttentionPanelProps = {
  flaggedTickets: FlaggedTicketItem[];
  /** Open tickets that aren't flagged, longest-running first; they fill the room flagged ones leave. */
  longestOpen?: OpenTicketItem[];
  day?: string;
  streamStatus: KitchenStreamStatus;
  hasData: boolean;
  isLoading: boolean;
  error: string | null;
  onRetry: () => void;
  className?: string;
};

// The workspace's main column: what needs a decision now, then what has been
// on the line longest, so the column is never half empty on a calm shift.
export default function NeedsAttentionPanel({
  flaggedTickets,
  longestOpen = [],
  day,
  streamStatus,
  hasData,
  isLoading,
  error,
  onRetry,
  className,
}: NeedsAttentionPanelProps) {
  const shown = flaggedTickets.slice(0, MAX_FLAGGED);
  const remaining = flaggedTickets.length - shown.length;
  // Longest-running rows only fill leftover room, and never while flagged ones are cut off.
  const longest = remaining > 0 ? [] : longestOpen.slice(0, MAX_ROWS - shown.length);
  const stale = Boolean(error) || streamStatus === "reconnecting" || streamStatus === "disconnected";

  return (
    <div className={cn("flex min-w-0 flex-col rounded-xl border border-hairline bg-card px-4 pb-3 sm:px-5", className)}>
      <section aria-labelledby="workspace-attention-heading">
        <div className="flex flex-wrap items-center justify-between gap-x-2 pt-1.5 pb-1">
          <div className="flex items-baseline gap-2.5">
            <h2 id="workspace-attention-heading" className="text-base font-semibold tracking-tight text-ink">
              Needs attention
            </h2>
            {hasData ? (
              <span className="text-sm font-semibold text-ink-muted tabular-nums">
                <span aria-hidden="true">{flaggedTickets.length}</span>
                <span className="sr-only">
                  {flaggedTickets.length} flagged {flaggedTickets.length === 1 ? "ticket" : "tickets"}
                </span>
              </span>
            ) : null}
          </div>
          <WorkspaceLink href={kitchenHref({ day })} className="-mr-2">
            View board
          </WorkspaceLink>
        </div>

        {isLoading ? (
          <ul aria-busy="true" aria-label="Loading flagged tickets" className="divide-y divide-hairline">
            {[
              { code: "w-32", sub: "w-44" },
              { code: "w-28", sub: "w-36" },
              { code: "w-36", sub: "w-40" },
              { code: "w-28", sub: "w-32" },
              { code: "w-32", sub: "w-40" },
            ].map((row, index) => (
              <li
                key={index}
                aria-hidden="true"
                className="grid grid-cols-[minmax(0,1fr)_auto_auto] items-center gap-x-3 py-2.5 sm:grid-cols-[minmax(0,1fr)_minmax(7rem,14rem)_auto]"
              >
                <div className="min-w-0 space-y-1.5">
                  <SkeletonBar className={`my-0 ${row.code}`} />
                  <SkeletonBar className={`my-0 h-3 opacity-75 ${row.sub}`} />
                </div>
                <span className="flex items-center gap-3">
                  <span className="hidden h-1.5 w-full rounded-full skeleton-shimmer sm:block" />
                  <SkeletonBar className="my-0 w-10" />
                </span>
                <span className="block size-8 rounded-md skeleton-shimmer" />
              </li>
            ))}
          </ul>
        ) : error && !hasData ? (
          <KitchenPanelError message={error} onRetry={onRetry} />
        ) : shown.length === 0 && hasData ? (
          <p className="flex items-start gap-2 rounded-md bg-surface-hover px-3 py-3 text-sm text-ink-muted">
            <CheckCircle2 className="mt-0.5 size-4 shrink-0" aria-hidden="true" />
            {stale
              ? "No flagged tickets in the last kitchen update."
              : longestOpen.length === 0
                ? "No open tickets. The line is clear."
                : "No tickets need attention."}
          </p>
        ) : hasData ? (
          <>
            {stale ? <p className="text-xs text-ink-muted">Showing the last kitchen update.</p> : null}
            <ul className="rows-in divide-y divide-hairline">
              {shown.map(({ ticket, reason, reasonLabel, elapsedMs: ms }) => {
                const { icon: Icon, tone } = CONDITIONS[reason];
                return (
                  <TicketRow
                    key={ticket.id}
                    ticket={ticket}
                    ms={ms}
                    flagged={reason !== "late"}
                    day={day}
                    status={
                      <span className={cn("inline-flex items-center gap-1.5 font-medium", tone)}>
                        <Icon className="size-3.5 shrink-0" aria-hidden="true" />
                        {reasonLabel}
                      </span>
                    }
                  />
                );
              })}
            </ul>
            {remaining > 0 ? (
              <div className="border-t border-hairline">
                <WorkspaceLink href={kitchenHref({ day })} className="-ml-2">
                  View {remaining} more flagged {remaining === 1 ? "ticket" : "tickets"}
                </WorkspaceLink>
              </div>
            ) : null}
          </>
        ) : null}
      </section>

      {hasData && !isLoading && longest.length > 0 ? (
        <section aria-labelledby="workspace-longest-heading" className="mt-3 border-t border-hairline pt-2">
          <h3 id="workspace-longest-heading" className="py-1 text-sm font-semibold text-ink-muted">
            Longest on the line
          </h3>
          <ul className="rows-in divide-y divide-hairline">
            {longest.map(({ ticket, elapsedMs: ms }) => (
              <TicketRow
                key={ticket.id}
                ticket={ticket}
                ms={ms}
                flagged={false}
                day={day}
                status={<span className="font-medium text-ink">{STAGE_LABEL[ticket.stage]}</span>}
              />
            ))}
          </ul>
        </section>
      ) : null}
    </div>
  );
}
