"use client";

import { X } from "lucide-react";
import { useEffect, useRef, useState, type RefObject } from "react";

type DateRange = { from?: string; to?: string };

type DateRangeFieldProps = {
  value: DateRange;
  onChange: (range: DateRange) => void;
  /** Latest selectable date (YYYY-MM-DD), normally today. Undefined leaves it open. */
  max?: string;
};

// Native date inputs open the platform calendar, keep keyboard entry, and
// follow the theme's color-scheme for the picker. Empty inputs read muted so
// the "mm/dd/yyyy" hint doesn't look like a chosen date.
const INPUT =
  "h-10 min-w-0 flex-1 cursor-pointer rounded-lg border border-control bg-field px-2.5 text-base text-ink outline-none focus-visible:border-primary focus-visible:ring-2 focus-visible:ring-primary/15 data-[empty=true]:text-ink-muted sm:w-40 sm:flex-none sm:px-3 md:text-sm [&::-webkit-calendar-picker-indicator]:cursor-pointer [&::-webkit-calendar-picker-indicator]:opacity-60 [&::-webkit-calendar-picker-indicator]:hover:opacity-100 [&::-webkit-calendar-picker-indicator]:focus-visible:opacity-100 [&::-webkit-calendar-picker-indicator]:focus-visible:outline-2 [&::-webkit-calendar-picker-indicator]:focus-visible:outline-primary";

// Typing a year digit by digit makes the browser report "0002-…", "0020-…"
// on the way to "2026-…". Only a full, plausible date (or a cleared field) is
// worth filtering on; anything in between (or past the latest allowed day,
// like "9202-…" mid-typing) stays a local draft.
/** Typing over a date passes through other valid dates digit by digit; wait for a pause before filtering. */
const SETTLE_MS = 400;

function isComplete(value: string, max: string | undefined) {
  if (value === "") return true;
  return Number(value.slice(0, 4)) >= 2000 && (max === undefined || value <= max);
}

type DateInputProps = {
  label: string;
  value: string | undefined;
  min?: string;
  max?: string;
  onCommit: (value: string | undefined) => void;
  inputRef?: RefObject<HTMLInputElement | null>;
};

/** One native date field that only reports complete, in-range dates; shared with the kitchen Day field. */
export function DateInput({ label, value, min, max, onCommit, inputRef }: DateInputProps) {
  const committed = value ?? "";
  const [draft, setDraft] = useState(committed);
  const [synced, setSynced] = useState(committed);
  const pending = useRef<ReturnType<typeof setTimeout>>(undefined);
  useEffect(() => () => clearTimeout(pending.current), []);
  // The filter changed from outside (Clear filters, the other field): show it.
  if (synced !== committed) {
    setSynced(committed);
    setDraft(committed);
  }

  return (
    <input
      ref={inputRef}
      type="date"
      aria-label={label}
      value={draft}
      min={min}
      max={max}
      data-empty={!draft}
      onChange={(e) => {
        const next = e.target.value;
        setDraft(next);
        clearTimeout(pending.current);
        if (isComplete(next, max) && next !== committed) {
          pending.current = setTimeout(() => onCommit(next || undefined), SETTLE_MS);
        }
      }}
      className={INPUT}
    />
  );
}

export default function DateRangeField({ value, onChange, max }: DateRangeFieldProps) {
  const { from, to } = value;
  const fromRef = useRef<HTMLInputElement>(null);

  return (
    <div role="group" aria-label="Filter by date" className="flex w-full items-center gap-2 sm:w-auto">
      <DateInput
        label="From date"
        value={from}
        max={to ?? max}
        inputRef={fromRef}
        // Picking a start after the end moves the end along, so the range never inverts.
        onCommit={(next) => onChange({ from: next, to: next && to && next > to ? next : to })}
      />
      <span aria-hidden="true" className="shrink-0 text-sm text-ink-muted">
        to
      </span>
      <DateInput
        label="To date"
        value={to}
        min={from}
        max={max}
        onCommit={(next) => onChange({ from: next && from && next < from ? next : from, to: next })}
      />
      {from || to ? (
        <button
          type="button"
          onClick={() => {
            onChange({});
            // The button removes itself; keep the keyboard user in the date group.
            fromRef.current?.focus();
          }}
          aria-label="Clear dates"
          // Phones are too narrow for it; "Clear filters" below covers them.
          className="hidden size-8 shrink-0 cursor-pointer place-items-center rounded-md text-ink-muted outline-none hover:bg-ink/6 hover:text-ink focus-visible:ring-2 focus-visible:ring-primary sm:grid motion-safe:animate-in motion-safe:fade-in-0 motion-safe:zoom-in-90 motion-safe:duration-150"
        >
          <X aria-hidden="true" className="size-4" />
        </button>
      ) : null}
    </div>
  );
}
