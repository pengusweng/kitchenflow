"use client";

import { cn } from "cn";
import { useNow } from "../../hooks/useNow";
import { ageTone, elapsedMs, flagReason, formatElapsed, isHandedOver, type KitchenTicket } from "../../utils/tickets";
import ElapsedBar from "../atoms/elapsed-bar";

const REASON: Record<NonNullable<ReturnType<typeof flagReason>>, string> = {
  late: "late",
  rework: "in rework",
  recheck: "waiting for a QC recheck",
};

function SinceSentDisplay({
  ticket,
  now,
  className,
}: {
  ticket: KitchenTicket;
  now: number;
  className?: string;
}) {
  const ms = elapsedMs(ticket, now);
  const reason = flagReason(ticket, now);
  // Handed over: the clock stopped at the handover, shown grey whatever it reached.
  const done = isHandedOver(ticket);
  return (
    <span className={cn("flex items-center gap-3", className)}>
      <span
        className={cn(
          "w-[3.25rem] shrink-0 font-semibold tabular-nums slashed-zero",
          reason ? "text-danger-ink" : done ? "text-ink-muted" : "text-ink",
        )}
      >
        {formatElapsed(ms)}
        {reason ? <span className="sr-only">, {REASON[reason]}</span> : null}
        {done ? <span className="sr-only">, handed over</span> : null}
      </span>
      <ElapsedBar ms={ms} tone={done ? "normal" : ageTone(ms)} flagged={reason !== null} className="min-w-12 flex-1" />
    </span>
  );
}

/** Subscribes to the 1-second clock only for open tickets, isolating re-renders to this cell. */
function LiveSinceSent({
  ticket,
  fallbackNow,
  className,
}: {
  ticket: KitchenTicket;
  fallbackNow: number;
  className?: string;
}) {
  const liveNow = useNow();
  return <SinceSentDisplay ticket={ticket} now={liveNow ?? fallbackNow} className={className} />;
}

// The live timer: time in the current stage (resetting on each stage change), or total time once handed over, then the bar.
export default function SinceSent({
  ticket,
  now,
  className,
}: {
  ticket: KitchenTicket;
  now: number;
  className?: string;
}) {
  if (isHandedOver(ticket)) {
    return <SinceSentDisplay ticket={ticket} now={now} className={className} />;
  }
  return <LiveSinceSent ticket={ticket} fallbackNow={now} className={className} />;
}
