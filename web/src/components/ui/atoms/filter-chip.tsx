"use client";

import { cn } from "cn";

type FilterChipProps = {
  label: string;
  /** Omitted while the counts are unknown (loading or failed), so no false "0" shows. */
  count?: number;
  selected: boolean;
  onClick: () => void;
};

export default function FilterChip({ label, count, selected, onClick }: FilterChipProps) {
  return (
    <button
      type="button"
      aria-pressed={selected}
      onClick={onClick}
      className={cn(
        "relative inline-flex h-10 cursor-pointer items-center gap-2 rounded-full border px-3.5 text-sm font-semibold outline-none focus-visible:ring-2 focus-visible:ring-primary",
        // Before FilterChipGroup hydrates and positions the sliding pill, keep a solid ink fill so SSR has zero flash.
        selected
          ? "border-transparent bg-ink text-card group-data-pill-ready/chips:bg-transparent"
          : "border-hairline text-ink hover:bg-surface-hover",
        "transition-[color,background-color,border-color] duration-200",
      )}
    >
      <span className="relative">{label}</span>
      {count === undefined ? null : (
        <span
          className={cn(
            "relative inline-flex h-5 min-w-5 items-center justify-center rounded-full px-1.5 text-xs font-semibold tabular-nums transition-colors duration-200",
            selected ? "bg-card/15 text-card" : "bg-surface-hover text-ink-muted",
          )}
        >
          {count}
        </span>
      )}
    </button>
  );
}
