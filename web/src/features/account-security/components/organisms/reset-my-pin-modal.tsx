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
import PinInput from "@/src/features/pin/components/molecules/pin-input";
import PasswordInput from "@/src/features/staff/components/molecules/password-input";
import { useResetMyPin } from "../../hooks/useResetMyPin";

type ResetMyPinModalProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSwitchToPassword?: () => void;
};

const SURFACE =
  "shadow-[0_8px_24px_rgba(25,41,62,0.14),0_2px_8px_rgba(25,41,62,0.08)] dark:shadow-none dark:ring-1 dark:ring-hairline";

export default function ResetMyPinModal({ open, onOpenChange, onSwitchToPassword }: ResetMyPinModalProps) {
  const pinRef = useRef<HTMLInputElement>(null);

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        showCloseButton={false}
        initialFocus={pinRef}
        className={`flex max-h-[calc(100dvh-2rem)] flex-col gap-0 overflow-hidden rounded-xl bg-card p-0 text-ink ring-0 sm:max-w-md ${SURFACE}`}
      >
        {/* Unmounts with the dialog portal so every open starts clean. */}
        <ResetMyPinBody
          pinRef={pinRef}
          onClose={() => onOpenChange(false)}
          onSwitchToPassword={onSwitchToPassword}
        />
      </DialogContent>
    </Dialog>
  );
}

type ResetMyPinBodyProps = {
  pinRef: RefObject<HTMLInputElement | null>;
  onClose: () => void;
  onSwitchToPassword?: () => void;
};

function ResetMyPinBody({ pinRef, onClose, onSwitchToPassword }: ResetMyPinBodyProps) {
  const confirmRef = useRef<HTMLInputElement>(null);
  const passwordRef = useRef<HTMLInputElement>(null);
  const [pin, setPin] = useState("");
  const [confirm, setConfirm] = useState("");
  const [password, setPassword] = useState("");
  const [saved, setSaved] = useState(false);

  const { submit, submitting, invalid, error, clearErrors } = useResetMyPin(() => {
    setSaved(true);
  });

  if (saved) {
    return (
      <div className="flex flex-col">
        <DialogHeader className="flex-row items-center justify-between gap-4 border-b border-hairline py-3 pr-3 pl-6">
          <DialogTitle className="text-base font-semibold text-ink">PIN updated</DialogTitle>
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
              <p className="text-sm font-semibold text-ink">Your PIN has been updated.</p>
              <DialogDescription className="text-sm leading-relaxed text-ink-muted">
                Use your new 4-digit PIN the next time you sign in or confirm a protected change.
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
        void submit(pin, confirm, password).then((field) => {
          if (field === "pin") pinRef.current?.focus();
          else if (field === "confirm") confirmRef.current?.focus();
          else if (field === "password") passwordRef.current?.focus();
        });
      }}
    >
      <DialogHeader className="flex-row items-center justify-between gap-4 border-b border-hairline py-3 pr-3 pl-6">
        <DialogTitle className="text-base font-semibold text-ink">Reset your PIN</DialogTitle>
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
          Choose a new 4-digit PIN and confirm with your current password. This also clears any PIN lockout.
        </DialogDescription>

        <div className="grid gap-2">
          <p aria-hidden="true" className="text-sm leading-5 font-semibold text-ink">
            New PIN
          </p>
          <PinInput
            ref={pinRef}
            stretch
            label="New 4-digit PIN"
            value={pin}
            onChange={(value) => {
              setPin(value);
              clearErrors();
            }}
            onComplete={() => confirmRef.current?.focus()}
            invalid={invalid?.field === "pin"}
            disabled={submitting}
            describedBy={error ? "reset-my-pin-error" : undefined}
          />
        </div>

        <div className="grid gap-2">
          <p aria-hidden="true" className="text-sm leading-5 font-semibold text-ink">
            Confirm new PIN
          </p>
          <PinInput
            ref={confirmRef}
            stretch
            label="Confirm new 4-digit PIN"
            value={confirm}
            onChange={(value) => {
              setConfirm(value);
              clearErrors();
            }}
            onComplete={() => passwordRef.current?.focus()}
            invalid={invalid?.field === "confirm"}
            disabled={submitting}
            describedBy={error ? "reset-my-pin-error" : undefined}
          />
        </div>

        <div className="grid gap-1.5">
          <label htmlFor="reset-my-pin-password" className="text-sm leading-5 font-semibold text-ink">
            Current password
          </label>
          <PasswordInput
            ref={passwordRef}
            id="reset-my-pin-password"
            value={password}
            onChange={(event) => {
              setPassword(event.target.value);
              clearErrors();
            }}
            autoComplete="current-password"
            placeholder="Enter your account password"
            aria-invalid={invalid?.field === "password" || undefined}
            aria-describedby={error ? "reset-my-pin-error" : "reset-my-pin-password-hint"}
            disabled={submitting}
          />
          <p id="reset-my-pin-password-hint" className="text-xs leading-5 text-ink-muted">
            Required to confirm this PIN change.
          </p>
        </div>

        {error ? (
          <p
            id="reset-my-pin-error"
            role="alert"
            className="flex items-start gap-2.5 rounded-lg bg-destructive/8 px-3 py-2.5 text-sm leading-5 text-danger-ink dark:text-destructive"
          >
            <CircleAlert aria-hidden="true" className="mt-px size-4 shrink-0 text-destructive" />
            {error}
          </p>
        ) : null}

        {onSwitchToPassword ? (
          <p className="text-xs text-ink-muted">
            <button
              type="button"
              onClick={onSwitchToPassword}
              disabled={submitting}
              className="cursor-pointer font-medium text-ink underline decoration-hairline underline-offset-4 transition-colors hover:decoration-ink focus-visible:rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary disabled:opacity-50"
            >
              Need to reset your password instead?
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
          {submitting ? "Saving…" : "Save new PIN"}
        </Button>
      </DialogFooter>
    </form>
  );
}
