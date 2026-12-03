"use client";

import { useRef, useState, type RefObject } from "react";
import { CircleAlert, CircleCheck, LoaderCircle, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { usePin } from "@/src/features/pin/hooks/usePin";
import PasswordInput from "@/src/features/staff/components/molecules/password-input";
import { useResetMyPassword } from "../../hooks/useResetMyPassword";

type ResetMyPasswordModalProps = {
  userId: string;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSwitchToPin?: () => void;
};

const SURFACE =
  "shadow-[0_8px_24px_rgba(25,41,62,0.14),0_2px_8px_rgba(25,41,62,0.08)] dark:shadow-none dark:ring-1 dark:ring-hairline";

export default function ResetMyPasswordModal({
  userId,
  open,
  onOpenChange,
  onSwitchToPin,
}: ResetMyPasswordModalProps) {
  const { isPrompting } = usePin();
  const passwordRef = useRef<HTMLInputElement>(null);

  return (
    <Dialog
      open={open}
      onOpenChange={(next) => {
        // The PIN confirmation dialog sits above this form; Escape/clicks there must not close it.
        if (!next && isPrompting) return;
        onOpenChange(next);
      }}
    >
      <DialogContent
        showCloseButton={false}
        initialFocus={passwordRef}
        className={`flex max-h-[calc(100dvh-2rem)] flex-col gap-0 overflow-hidden rounded-xl bg-card p-0 text-ink ring-0 sm:max-w-md ${SURFACE}`}
      >
        <ResetMyPasswordBody
          userId={userId}
          passwordRef={passwordRef}
          onClose={() => onOpenChange(false)}
          onSwitchToPin={onSwitchToPin}
        />
      </DialogContent>
    </Dialog>
  );
}

type ResetMyPasswordBodyProps = {
  userId: string;
  passwordRef: RefObject<HTMLInputElement | null>;
  onClose: () => void;
  onSwitchToPin?: () => void;
};

function ResetMyPasswordBody({ userId, passwordRef, onClose, onSwitchToPin }: ResetMyPasswordBodyProps) {
  const confirmRef = useRef<HTMLInputElement>(null);
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [saved, setSaved] = useState(false);

  const { submit, submitting, invalid, error, clearErrors } = useResetMyPassword(userId, () => {
    setSaved(true);
  });

  if (saved) {
    return (
      <div className="flex flex-col">
        <DialogHeader className="flex-row items-center justify-between gap-4 border-b border-hairline py-3 pr-3 pl-6">
          <DialogTitle className="text-base font-semibold text-ink">Password updated</DialogTitle>
          <DialogClose
            render={<Button type="button" variant="ghost" size="icon-lg" className="size-10 text-ink-muted hover:text-ink" />}
          >
            <X aria-hidden="true" className="size-5" />
            <span className="sr-only">Close</span>
          </DialogClose>
        </DialogHeader>

        <div className="flex flex-col gap-3 px-6 pt-6 pb-6" role="status">
          <div className="flex items-start gap-3">
            <CircleCheck
              aria-hidden="true"
              className="mt-0.5 size-5 shrink-0 text-[#166B3A] dark:text-[oklch(0.76_0.13_150)]"
            />
            <div className="space-y-1">
              <p className="text-sm font-semibold text-ink">Your password has been updated.</p>
              <DialogDescription className="text-sm leading-relaxed text-ink-muted">
                You stay signed in on this device. Any other signed-in devices have been signed out.
              </DialogDescription>
            </div>
          </div>
        </div>

        <DialogFooter className="mx-0 mb-0 border-hairline bg-transparent px-6 py-4">
          <Button type="button" size="lg" className="h-10 px-5 font-semibold" onClick={onClose}>
            Done
          </Button>
        </DialogFooter>
      </div>
    );
  }

  return (
    <form
      noValidate
      className="flex min-h-0 flex-1 flex-col"
      onSubmit={(event) => {
        event.preventDefault();
        if (submitting) return;
        void submit(password, confirm).then((field) => {
          if (field === "password") passwordRef.current?.focus();
          else if (field === "confirm") confirmRef.current?.focus();
        });
      }}
    >
      <DialogHeader className="flex-row items-center justify-between gap-4 border-b border-hairline py-3 pr-3 pl-6">
        <DialogTitle className="text-base font-semibold text-ink">Reset your password</DialogTitle>
        <DialogClose
          disabled={submitting}
          render={<Button type="button" variant="ghost" size="icon-lg" className="size-10 text-ink-muted hover:text-ink" />}
        >
          <X aria-hidden="true" className="size-5" />
          <span className="sr-only">Close</span>
        </DialogClose>
      </DialogHeader>

      <div className="flex min-h-0 flex-col gap-5 overflow-y-auto px-6 pt-5 pb-6">
        <DialogDescription className="text-sm leading-relaxed text-ink-muted">
          Choose a new sign-in password. You&apos;ll confirm this change with your 4-digit PIN on the next step.
        </DialogDescription>

        <div className="grid gap-1.5">
          <label htmlFor="reset-my-password-new" className="text-sm leading-5 font-semibold text-ink">
            New password
          </label>
          <PasswordInput
            ref={passwordRef}
            id="reset-my-password-new"
            value={password}
            onChange={(event) => {
              setPassword(event.target.value);
              clearErrors();
            }}
            autoComplete="new-password"
            placeholder="8 to 32 characters"
            aria-invalid={invalid?.field === "password" || undefined}
            aria-describedby={error ? "reset-my-password-error" : "reset-my-password-hint"}
            disabled={submitting}
          />
          <p id="reset-my-password-hint" className="text-xs leading-5 text-ink-muted">
            Use 8 to 32 characters. Other signed-in devices will be signed out when you save.
          </p>
        </div>

        <div className="grid gap-1.5">
          <label htmlFor="reset-my-password-confirm" className="text-sm leading-5 font-semibold text-ink">
            Confirm new password
          </label>
          <PasswordInput
            ref={confirmRef}
            id="reset-my-password-confirm"
            value={confirm}
            onChange={(event) => {
              setConfirm(event.target.value);
              clearErrors();
            }}
            autoComplete="new-password"
            placeholder="Re-enter your new password"
            aria-invalid={invalid?.field === "confirm" || undefined}
            aria-describedby={error ? "reset-my-password-error" : undefined}
            disabled={submitting}
          />
        </div>

        {error ? (
          <p
            id="reset-my-password-error"
            role="alert"
            className="flex items-start gap-2.5 rounded-lg bg-destructive/8 px-3 py-2.5 text-sm leading-5 text-danger-ink dark:text-destructive"
          >
            <CircleAlert aria-hidden="true" className="mt-px size-4 shrink-0 text-destructive" />
            {error}
          </p>
        ) : null}

        {onSwitchToPin ? (
          <p className="text-xs text-ink-muted">
            <button
              type="button"
              onClick={onSwitchToPin}
              disabled={submitting}
              className="cursor-pointer font-medium text-ink underline decoration-hairline underline-offset-4 transition-colors hover:decoration-ink focus-visible:rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary disabled:opacity-50"
            >
              Forgot your PIN? Reset it with your password
            </button>
          </p>
        ) : null}
      </div>

      <DialogFooter className="mx-0 mb-0 border-hairline bg-transparent px-6 py-4">
        <DialogClose
          disabled={submitting}
          render={<Button type="button" variant="outline" size="lg" className="h-10 px-4 font-semibold" />}
        >
          Cancel
        </DialogClose>
        <Button type="submit" size="lg" className="h-10 px-4 font-semibold" disabled={submitting} aria-busy={submitting}>
          {submitting ? <LoaderCircle aria-hidden="true" className="animate-spin" /> : null}
          {submitting ? "Updating…" : "Continue with PIN"}
        </Button>
      </DialogFooter>
    </form>
  );
}
