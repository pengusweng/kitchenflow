import { CircleAlert, RotateCcw } from "lucide-react";

type LoadErrorProps = {
  message: string;
  onRetry: () => void;
  /** True while the retry is in flight. */
  retrying?: boolean;
};

// A failed load reads as a failure, never as "nothing here": the error tone,
// the reason, and one way out. Sits in a table's empty slot or below a filter bar.
export default function LoadError({ message, onRetry, retrying = false }: LoadErrorProps) {
  return (
    <span
      role="alert"
      className="inline-flex flex-wrap items-center justify-center gap-x-3 gap-y-2 text-danger-ink dark:text-destructive"
    >
      <span className="inline-flex items-center gap-2">
        <CircleAlert aria-hidden="true" className="size-4 shrink-0" />
        {message}
      </span>
      <button
        type="button"
        onClick={onRetry}
        disabled={retrying}
        className="inline-flex h-8 cursor-pointer items-center gap-1.5 rounded-md border border-hairline bg-card px-3 font-semibold text-ink outline-none hover:bg-ink/6 focus-visible:ring-2 focus-visible:ring-primary disabled:cursor-wait disabled:opacity-60"
      >
        <RotateCcw aria-hidden="true" className="size-3.5" />
        Try again
      </button>
    </span>
  );
}
