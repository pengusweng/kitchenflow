import { CircleAlert, CircleCheck, X } from "lucide-react";

type ActionNoticeProps = {
  /** A failed row action; wins over `message`. */
  error?: string | null;
  /** A row action that worked, e.g. "Maria's account was updated." */
  message?: string | null;
  onDismiss: () => void;
};

// The outcome of a table row action, shown above the table because no dialog
// is open to show it. Renders nothing when there's nothing to say.
export default function ActionNotice({ error, message, onDismiss }: ActionNoticeProps) {
  if (!error && !message) return null;
  return (
    <div
      role={error ? "alert" : "status"}
      className={`mt-4 flex items-start gap-2.5 rounded-lg px-3 py-2.5 text-sm leading-5 ${
        error ? "bg-destructive/8 text-danger-ink dark:text-destructive" : "bg-surface-hover text-ink"
      }`}
    >
      {error ? (
        <CircleAlert aria-hidden="true" className="mt-px size-4 shrink-0 text-destructive" />
      ) : (
        <CircleCheck
          aria-hidden="true"
          className="mt-px size-4 shrink-0 text-[#1f7a45] dark:text-[oklch(0.76_0.13_150)]"
        />
      )}
      <p className="flex-1">{error ?? message}</p>
      <button
        type="button"
        onClick={onDismiss}
        aria-label="Dismiss"
        className="-my-1 grid size-7 shrink-0 cursor-pointer place-items-center rounded-md text-ink-muted outline-none hover:bg-ink/6 hover:text-ink focus-visible:ring-2 focus-visible:ring-primary"
      >
        <X aria-hidden="true" className="size-4" />
      </button>
    </div>
  );
}
