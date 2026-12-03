"use client";

import { DateInput } from "@/src/components/ui/molecules/date-range-field";

type DayFieldProps = {
  /** The day shown (YYYY-MM-DD); undefined until the browser knows today's date. */
  value: string | undefined;
  /** Today (YYYY-MM-DD): the latest day there is. */
  max: string | undefined;
  /** Undefined means back to today. */
  onChange: (day: string | undefined) => void;
};

// Native date input, like the orders filter: the platform calendar, keyboard
// entry, and the theme's color-scheme for the picker. Away from today, a quiet
// "Today" link comes back to the live board in one click.
export default function DayField({ value, max, onChange }: DayFieldProps) {
  const past = value !== undefined && max !== undefined && value < max;

  return (
    <div className="flex items-center gap-3">
      {/* Typed digit by digit, a date only counts once it's whole, so the board never jumps to "0002-…". */}
      <DateInput label="Day" value={value} max={max} onCommit={onChange} />
      {past ? (
        <button
          type="button"
          onClick={() => onChange(undefined)}
          className="cursor-pointer rounded-md px-1 text-sm font-semibold whitespace-nowrap text-ink underline decoration-hairline underline-offset-4 outline-none hover:decoration-ink focus-visible:ring-2 focus-visible:ring-primary motion-safe:animate-in motion-safe:fade-in-0 motion-safe:duration-200"
        >
          Today
        </button>
      ) : null}
    </div>
  );
}
