"use client";

import { ChevronDown, ChevronRight } from "lucide-react";
import Link from "next/link";
import { useId, useState } from "react";
import { cn } from "cn";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import type { MenuBrand } from "@/src/features/menu/utils/menu";
import { formatUsePrice, itemCount, usesByBrand, type Modifier, type ModifierUse } from "../../utils/modifiers";
import InactivePill from "../atoms/inactive-pill";

type UsedOnListProps = {
  modifier: Modifier;
  /** Undefined while they load. */
  uses: ModifierUse[] | undefined;
  /** Why they couldn't be loaded. */
  error?: string;
  brands: MenuBrand[];
};

// Where the modifier shows up at the counter, and what each item charges for
// it. Worth seeing before an edit or a deactivation. Prices and stock are set
// per item, so they're changed from the menu, not here.
export default function UsedOnList({ modifier, uses, error, brands }: UsedOnListProps) {
  // The list row already knows how many, so the heading doesn't wait for the items.
  const count = uses?.length ?? modifier.useCount;

  return (
    <section aria-labelledby="modifier-used-on-heading" aria-busy={!uses && !error} className="mt-5">
      <div className="flex items-baseline justify-between gap-3 border-b border-hairline pb-2">
        <h3 id="modifier-used-on-heading" className="text-sm font-semibold text-ink">
          Used on
          {count > 0 ? <span className="ml-2 font-normal text-ink-muted tabular-nums">{itemCount(count)}</span> : null}
        </h3>
        <Link
          href="/dashboard/menu"
          className="group inline-flex min-h-6 items-center gap-0.5 rounded-sm text-sm font-semibold text-ink underline decoration-hairline underline-offset-4 transition-colors duration-150 ease-out outline-none hover:decoration-ink focus-visible:ring-2 focus-visible:ring-primary"
        >
          Open menu
          <ChevronRight
            aria-hidden="true"
            className="size-3.5 motion-safe:transition-transform motion-safe:duration-150 motion-safe:ease-out motion-safe:group-hover:translate-x-0.5"
            strokeWidth={2.25}
          />
        </Link>
      </div>

      <UsedOnBody key={modifier.id} modifier={modifier} uses={uses} error={error} brands={brands} count={count} />
    </section>
  );
}

function BrandGroup({
  brand,
  uses,
  retired,
  defaultOpen,
}: {
  brand: MenuBrand;
  uses: ModifierUse[];
  retired: boolean;
  defaultOpen: boolean;
}) {
  const [open, setOpen] = useState(defaultOpen);
  const panelId = useId();

  return (
    <div className="border-t border-hairline first:border-t-0">
      <button
        type="button"
        aria-expanded={open}
        aria-controls={panelId}
        onClick={() => setOpen((prev) => !prev)}
        className="-mx-2 my-1 flex min-h-11 w-[calc(100%+1rem)] cursor-pointer items-center justify-between gap-3 rounded-lg px-2 py-2 text-left transition-colors duration-150 ease-out outline-none hover:bg-surface-hover focus-visible:ring-2 focus-visible:ring-primary"
      >
        <span className="flex min-w-0 items-center gap-2.5 text-sm font-semibold text-ink">
          <span
            aria-hidden="true"
            className="size-2.5 shrink-0 rounded-full"
            style={{ backgroundColor: brand.accent }}
          />
          <span className="truncate">{brand.name}</span>
        </span>
        <span className="flex shrink-0 items-center gap-2 text-xs font-medium text-ink-muted tabular-nums">
          <span>{itemCount(uses.length)}</span>
          <ChevronDown
            aria-hidden="true"
            className={cn(
              "size-4 text-ink-muted motion-safe:transition-transform motion-safe:duration-200 motion-safe:ease-out-expo",
              open && "rotate-180",
            )}
          />
        </span>
      </button>

      <div
        id={panelId}
        inert={!open}
        className={cn(
          "grid transition-[grid-template-rows,opacity] duration-200 ease-out-expo motion-reduce:transition-none",
          open ? "grid-rows-[1fr] opacity-100" : "grid-rows-[0fr] opacity-0",
        )}
      >
        <div className="min-h-0 overflow-hidden">
          <ul className="pb-2 pl-5">
            {uses.map((use) => (
              <li
                key={use.id}
                className="flex items-center justify-between gap-3 border-t border-hairline py-2.5 first:border-t-0 first:pt-1"
              >
                <span className="flex min-w-0 flex-col gap-0.5">
                  <span
                    className={cn(
                      "text-sm font-semibold",
                      retired || !use.itemActive ? "text-ink-muted" : "text-ink",
                    )}
                  >
                    {use.itemName}
                    {use.itemActive ? null : <InactivePill className="ml-2 align-[1px]" />}
                  </span>
                  <span className="font-mono text-xs break-words text-ink-muted tabular-nums slashed-zero">
                    {use.itemCode}
                  </span>
                </span>
                <span
                  className={cn(
                    "shrink-0 text-right text-sm font-medium tabular-nums slashed-zero",
                    retired || use.price === 0 ? "text-ink-muted" : "text-ink",
                  )}
                >
                  {formatUsePrice(use.price)}
                </span>
              </li>
            ))}
          </ul>
        </div>
      </div>
    </div>
  );
}

function UsedOnBody({ modifier, uses, error, brands, count }: UsedOnListProps & { count: number }) {
  if (error) return <p className="py-4 text-sm leading-5 text-danger-ink">{error}</p>;

  if (!uses) {
    // Match the collapsible brand-row rhythm while usage loads.
    const rows = Math.min(Math.max(count > 1 ? 2 : 1, 1), 3);
    return (
      <div aria-hidden="true" className="divide-y divide-hairline pt-1 motion-safe:animate-pulse">
        {Array.from({ length: rows }, (_, i) => (
          <div key={i} className="flex min-h-11 items-center justify-between gap-3 py-2.5">
            <span className="flex items-center gap-2.5">
              <span className="size-2.5 rounded-full bg-ink/12" />
              <SkeletonBar className={i % 2 ? "w-28" : "w-36"} />
            </span>
            <SkeletonBar className="w-16" />
          </div>
        ))}
      </div>
    );
  }

  const groups = usesByBrand(uses, brands);
  // Muted all over once retired: none of these items can sell it now.
  const retired = !modifier.active;

  return (
    <>
      {groups.length === 0 ? (
        <p className="py-4 text-sm leading-5 text-ink-muted">
          Not on any menu item yet. Add it to an item from Menu &amp; availability, where each item sets its own price.
        </p>
      ) : (
        <div className="pt-1">
          {groups.map(({ brand, uses: brandUses }) => (
            <BrandGroup
              key={brand.id}
              brand={brand}
              uses={brandUses}
              retired={retired}
              defaultOpen={groups.length === 1}
            />
          ))}
        </div>
      )}
    </>
  );
}
