"use client";

import { Tooltip } from "@base-ui/react/tooltip";
import Link from "next/link";
import type { LucideIcon } from "lucide-react";
import { cn } from "cn";

type IconActionProps = {
  icon: LucideIcon;
  /** The word shown on hover and focus, e.g. "Edit". */
  tooltip: string;
  /** What a screen reader hears, naming the row, e.g. "Edit Juan Dela Cruz". */
  label: string;
  onClick?: () => void;
  /** Navigation actions stay real links, including open-in-new-tab support. */
  href?: string;
  /** Danger tints the icon on hover and focus only, so a column of them stays calm at rest. */
  tone?: "default" | "danger";
};

// An icon-only row action. The icon alone isn't enough to go on, so the word
// appears on hover and on keyboard focus; touch screens get a 44px target.
export default function IconAction({ icon: Icon, tooltip, label, onClick, href, tone = "default" }: IconActionProps) {
  return (
    <Tooltip.Root>
      <Tooltip.Trigger
        delay={250}
        render={
          href ? (
            <Link href={href} aria-label={label} className={actionClass(tone)} />
          ) : (
            <button type="button" aria-label={label} onClick={onClick} className={actionClass(tone)} />
          )
        }
      >
        <Icon aria-hidden="true" className="size-4" strokeWidth={2.25} />
      </Tooltip.Trigger>
      <Tooltip.Portal>
        <Tooltip.Positioner side="top" sideOffset={6} className="z-50">
          <Tooltip.Popup className="rounded-md bg-ink px-2 py-1 text-xs font-semibold text-card shadow-[0_2px_8px_rgba(25,41,62,0.18)] transition-opacity duration-150 data-[ending-style]:opacity-0 data-[starting-style]:opacity-0">
            {tooltip}
          </Tooltip.Popup>
        </Tooltip.Positioner>
      </Tooltip.Portal>
    </Tooltip.Root>
  );
}

function actionClass(tone: "default" | "danger") {
  return cn(
    "inline-grid size-8 shrink-0 cursor-pointer place-items-center rounded-md text-ink-muted transition-colors outline-none hover:bg-ink/6 focus-visible:ring-2 focus-visible:ring-primary active:bg-ink/10 pointer-coarse:size-11",
    tone === "danger"
      ? "hover:bg-destructive/10 hover:text-danger-ink focus-visible:text-danger-ink"
      : "hover:text-ink focus-visible:text-ink",
  );
}
