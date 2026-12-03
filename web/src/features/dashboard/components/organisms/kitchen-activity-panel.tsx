import Link from "next/link";
import { CheckCircle2 } from "lucide-react";
import { cn } from "cn";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import type { KitchenStreamStatus } from "@/src/features/kitchen-overview/hooks/useDayTickets";
import WorkspaceLink from "../atoms/workspace-link";
import KitchenPanelError from "../molecules/kitchen-panel-error";
import { kitchenHref, STAGE_BAR_TONE, type KitchenActivitySummary } from "../../utils/workspace";

type KitchenActivityPanelProps = {
  summary: KitchenActivitySummary | null;
  day?: string;
  streamStatus: KitchenStreamStatus;
  isLoading: boolean;
  error: string | null;
  onRetry: () => void;
  className?: string;
};

const CONNECTION = {
  connecting: { label: "Connecting", tone: "text-ink-muted" },
  reconnecting: { label: "Reconnecting", tone: "text-primary-ink" },
  disconnected: { label: "Disconnected", tone: "text-primary-ink" },
} satisfies Record<Exclude<KitchenStreamStatus, "idle" | "live">, { label: string; tone: string }>;

const SHARE = new Intl.NumberFormat("en-PH", { maximumFractionDigits: 1 });

function shareLabel(percent: number) {
  return percent < 0.1 ? "<0.1%" : `${SHARE.format(percent)}%`;
}

/**
 * Open tickets that fill the bar. Below this the coloured part covers only its
 * share, so one ticket reads as a light line, not a full one; past it the bar
 * is full and the stages split it.
 */
const FULL_LINE = 20;

function TicketDistribution({ summary }: { summary: KitchenActivitySummary }) {
  const segments = summary.stages.filter(({ count }) => count > 0);
  const spare = Math.max(0, FULL_LINE - summary.totalOpen);
  if (segments.length === 0) {
    return <p className="rounded-md bg-surface-hover px-3 py-2 text-sm text-ink-muted">No active kitchen tickets.</p>;
  }

  return (
    <div
      // Only animate redistribution when the same statuses remain present.
      key={segments.map(({ stage }) => stage).join(",")}
      role="img"
      aria-label={`Active ticket distribution: ${segments
        .map(({ label, count, exactPct }) => `${label} ${count} (${shareLabel(exactPct)})`)
        .join(", ")}`}
      className="flex h-2.5 w-full overflow-hidden rounded-full bg-surface-hover"
    >
      {segments.map(({ stage, label, count, exactPct }) => (
        <div
          key={stage}
          data-stage={stage}
          style={{ flexGrow: count }}
          title={`${label}: ${count} (${shareLabel(exactPct)})`}
          className={cn("min-w-0 basis-0 bg-current motion-safe:transition-[flex-grow] motion-safe:duration-200 motion-safe:ease-out-expo", STAGE_BAR_TONE[stage])}
        />
      ))}
      {/* The unused part of the line, so the coloured part grows with the ticket count. */}
      {spare > 0 ? (
        <div
          data-stage="spare"
          style={{ flexGrow: spare }}
          aria-hidden="true"
          className="min-w-0 basis-0 motion-safe:transition-[flex-grow] motion-safe:duration-200 motion-safe:ease-out-expo"
        />
      ) : null}
    </div>
  );
}

export default function KitchenActivityPanel({
  summary,
  day,
  streamStatus,
  isLoading,
  error,
  onRetry,
  className,
}: KitchenActivityPanelProps) {
  const connection = streamStatus === "idle" || streamStatus === "live" ? null : CONNECTION[streamStatus];

  return (
    <section
      aria-labelledby="workspace-kitchen-heading"
      className={cn("min-w-0 rounded-xl border border-hairline bg-card px-4 pb-3 sm:px-5", className)}
    >
      <div className="pt-1.5 pb-2">
        <div className="flex items-center justify-between gap-x-2">
          <h2 id="workspace-kitchen-heading" className="text-base font-semibold tracking-tight text-ink">
            Kitchen activity
          </h2>
          <WorkspaceLink href={kitchenHref({ day })} className="-mr-2 shrink-0">Kitchen overview</WorkspaceLink>
        </div>
        <div className="flex min-h-5 items-center justify-between gap-x-2">
          {summary ? (
            <span className="text-sm font-semibold text-ink tabular-nums">{summary.totalOpen} open</span>
          ) : isLoading ? (
            <SkeletonBar className="h-4 w-14" />
          ) : (
            <span aria-hidden="true" />
          )}
          <span role="status" className={cn("inline-flex items-center gap-1.5 text-xs font-medium", connection?.tone)}>
            {connection ? (
              <>
                <span
                  className={cn(
                    "size-1.5 rounded-full bg-current",
                    streamStatus === "reconnecting" && "motion-safe:animate-pulse",
                  )}
                  aria-hidden="true"
                />
                {connection.label}
              </>
            ) : null}
          </span>
        </div>
      </div>

      {isLoading ? (
        <div aria-busy="true" aria-label="Loading kitchen activity" className="space-y-2">
          <span aria-hidden="true" className="block h-2.5 w-full rounded-full skeleton-shimmer" />
          <ul aria-hidden="true" className="divide-y divide-hairline">
            {["w-20", "w-24", "w-28", "w-24", "w-20", "w-28", "w-24"].map((width, index) => (
              <li
                key={index}
                className="flex min-h-11 items-center justify-between gap-3 px-2 lg:pointer-fine:min-h-9"
              >
                <span className="flex items-center gap-2.5">
                  <span className="size-2 shrink-0 rounded-full skeleton-shimmer" />
                  <SkeletonBar className={`my-0 ${width}`} />
                </span>
                <SkeletonBar className="my-0 w-7" />
              </li>
            ))}
          </ul>
        </div>
      ) : summary && summary.totalOpen === 0 ? (
        // Nothing on the line: one sentence, not seven rows of zero.
        <div className="space-y-2">
          {error || streamStatus === "reconnecting" || streamStatus === "disconnected" ? (
            <p className="text-xs text-ink-muted">Showing the last kitchen update.</p>
          ) : null}
          <p className="flex items-center gap-2 text-sm text-ink-muted">
            <CheckCircle2 className="size-4 shrink-0" aria-hidden="true" />
            No open tickets. The line is clear.
          </p>
        </div>
      ) : summary ? (
        <div className="space-y-2">
          {error || streamStatus === "reconnecting" || streamStatus === "disconnected" ? (
            <p className="text-xs text-ink-muted">Showing the last kitchen update.</p>
          ) : null}
          <TicketDistribution summary={summary} />
          <ul className="divide-y divide-hairline">
            {summary.stages.map(({ stage, label, count }) => (
              <li key={stage}>
                <Link
                  href={kitchenHref({ day, stage })}
                  className="flex min-h-11 items-center justify-between gap-3 rounded-md px-2 py-1 text-sm transition-colors duration-150 ease-out hover:bg-surface-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ink-muted lg:pointer-fine:min-h-9"
                >
                  <span className={cn("flex min-w-0 items-center gap-2.5", count === 0 ? "text-ink-muted" : "font-medium text-ink")}>
                    <span
                      className={cn(
                        "size-2 shrink-0 rounded-full",
                        stage === "QUEUED" || stage === "FOR_CHECKING" ? "ring-1 ring-current ring-inset" : "bg-current",
                        STAGE_BAR_TONE[stage],
                      )}
                      aria-hidden="true"
                    />
                    {label}
                  </span>
                  <span className={cn("shrink-0 font-semibold tabular-nums", count === 0 ? "text-ink-muted" : "text-ink")}>
                    {count}
                  </span>
                </Link>
              </li>
            ))}
          </ul>
        </div>
      ) : error ? <KitchenPanelError message={error} onRetry={onRetry} /> : null}
    </section>
  );
}
