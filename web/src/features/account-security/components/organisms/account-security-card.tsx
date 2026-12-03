"use client";

import { KeyRound, LockKeyhole, ShieldCheck } from "lucide-react";
import { useAccountSecurity } from "../../containers/account-security-provider";

type AccountSecurityCardProps = {
  userId: string;
};

/**
 * Calm, secondary utility strip at the bottom of the Superadmin Workspace so
 * non-technical users can reset their own PIN or password without digging
 * through menus, while live operational cards keep the top of the page.
 */
export default function AccountSecurityCard({ userId }: AccountSecurityCardProps) {
  const { openResetPin, openResetPassword } = useAccountSecurity();

  return (
    <section
      aria-labelledby="workspace-account-security-heading"
      className="flex flex-col gap-3 rounded-xl border border-hairline bg-card px-4 py-3.5 sm:flex-row sm:items-center sm:justify-between sm:gap-4 sm:px-5"
    >
      <div className="flex min-w-0 items-start gap-3">
        <span
          aria-hidden="true"
          className="mt-0.5 grid size-9 shrink-0 place-items-center rounded-lg bg-surface-hover text-ink-muted"
        >
          <ShieldCheck className="size-4" />
        </span>
        <div className="min-w-0 space-y-0.5">
          <h2 id="workspace-account-security-heading" className="text-sm font-semibold text-ink">
            Your account security
          </h2>
          <p className="text-sm text-ink-muted">
            Update your 4-digit PIN or sign-in password anytime.
          </p>
        </div>
      </div>

      <div className="flex flex-wrap items-center gap-2.5 sm:shrink-0">
        <button
          type="button"
          onClick={() => openResetPin(userId)}
          className="inline-flex min-h-10 cursor-pointer items-center justify-center gap-2 rounded-lg border border-hairline bg-card px-3.5 text-sm font-medium text-ink transition-[color,background-color,transform] duration-150 ease-out hover:bg-surface-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary motion-safe:active:scale-[0.97] pointer-coarse:min-h-11"
        >
          <KeyRound aria-hidden="true" className="size-4 text-ink-muted" />
          Reset PIN
        </button>
        <button
          type="button"
          onClick={() => openResetPassword(userId)}
          className="inline-flex min-h-10 cursor-pointer items-center justify-center gap-2 rounded-lg border border-hairline bg-card px-3.5 text-sm font-medium text-ink transition-[color,background-color,transform] duration-150 ease-out hover:bg-surface-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary motion-safe:active:scale-[0.97] pointer-coarse:min-h-11"
        >
          <LockKeyhole aria-hidden="true" className="size-4 text-ink-muted" />
          Reset password
        </button>
      </div>
    </section>
  );
}
