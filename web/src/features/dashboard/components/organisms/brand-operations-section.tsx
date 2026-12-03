import Link from "next/link";
import { ChevronRight } from "lucide-react";
import type { ReactNode } from "react";
import { cn } from "cn";
import BrandMark from "@/src/components/ui/atoms/brand-mark";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import type { BrandRecipeRow } from "../../hooks/useWorkspaceData";
import { menuHref, recipesHref, type BrandOperationRow, type WorkspaceBrand } from "../../utils/workspace";

type MetricLinkProps = {
  label: string;
  brandName: string;
  value: number | null;
  href: string;
  isLoading: boolean;
  isError: boolean;
  highlightIfPositive?: boolean;
};

function MetricLink({ label, brandName, value, href, isLoading, isError, highlightIfPositive }: MetricLinkProps) {
  const emphasized = highlightIfPositive && value !== null && value > 0;
  const reading = isLoading ? "Loading" : isError || value === null ? "Unavailable" : value.toLocaleString();

  return (
    <Link
      href={href}
      aria-label={`${label} for ${brandName}, ${reading}`}
      className="group -mx-2 flex min-w-0 min-h-12 flex-col justify-between gap-0.5 rounded-md px-2 py-1 transition-colors duration-150 ease-out hover:bg-surface-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ink-muted"
    >
      <span className="flex items-start justify-between gap-1 text-xs font-medium text-ink-muted transition-colors duration-150 ease-out group-hover:text-ink">
        <span>{label}</span>
        <ChevronRight
          className="mt-px size-3.5 shrink-0 motion-safe:transition-transform motion-safe:duration-150 motion-safe:ease-out motion-safe:group-hover:translate-x-0.5"
          aria-hidden="true"
        />
      </span>

      <span className="block">
        {isLoading ? (
          <SkeletonBar className="my-0.5 h-6 w-10 rounded-md" />
        ) : isError || value === null ? (
          <span className="text-lg font-semibold tabular-nums text-ink-muted" aria-label="Unavailable">
            —
          </span>
        ) : (
          <span
            className={cn(
              "text-xl font-semibold tracking-tight tabular-nums",
              emphasized ? "text-primary-ink" : "text-ink",
            )}
          >
            {value.toLocaleString()}
          </span>
        )}
      </span>
    </Link>
  );
}

function BrandCard({ brand, children }: { brand: WorkspaceBrand; children: ReactNode }) {
  return (
    <article className="relative flex min-w-0 flex-col gap-2.5 rounded-xl border border-hairline bg-card px-4 py-3">
      <div className="flex min-h-20 flex-col items-center justify-center">
        <h3 className="flex w-full min-w-0 justify-center">
          <BrandMark code={brand.code} name={brand.name} logoUrl={brand.logoUrl} />
        </h3>
        {!brand.isActive ? (
          <span className="text-xs text-ink-muted">
            Inactive
          </span>
        ) : null}
      </div>

      <div className="grid flex-1 grid-cols-2 gap-4 border-t border-hairline pt-2">{children}</div>
    </article>
  );
}

/**
 * One line per brand: its logo at row size, then how many of its items are
 * off. Fits a narrow side column and stays one short list however many brands
 * there are.
 */
function BrandRows({ rows, menuLoading, menuError }: { rows: BrandOperationRow[]; menuLoading: boolean; menuError: boolean }) {
  return (
    <ul className="divide-y divide-hairline rounded-xl border border-hairline bg-card px-2">
      {rows.map(({ brand, unavailableItems, availableItems }) => {
        const reading = menuLoading
          ? "Loading"
          : menuError || unavailableItems === null
            ? "Unavailable"
            : unavailableItems.toLocaleString();
        const off = unavailableItems !== null && unavailableItems > 0;
        return (
          <li key={brand.id}>
            <div className="my-1 flex min-h-14 items-center justify-between gap-3 rounded-md px-2 text-sm">
              <span className="flex min-w-0 items-center gap-2.5">
                <BrandMark code={brand.code} name={brand.name} logoUrl={brand.logoUrl} size="sm" />
                {brand.isActive ? null : <span className="text-xs text-ink-muted">Inactive</span>}
              </span>
              <span className="flex shrink-0 items-center gap-1 text-ink-muted">
                <Link
                  href={menuHref({ brandCode: brand.code, availability: "available" })}
                  aria-label={`Available items for ${brand.name}, ${menuLoading ? "Loading" : menuError || availableItems === null ? "Unavailable" : availableItems.toLocaleString()}`}
                  className="group flex items-center gap-1 rounded-md px-1.5 py-1 transition-colors duration-150 ease-out hover:bg-surface-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ink-muted"
                >
                  {menuLoading ? (
                    <SkeletonBar className="h-4 w-12 motion-safe:animate-pulse" />
                  ) : menuError || availableItems === null ? (
                    <span>—</span>
                  ) : (
                    <span className="tabular-nums">{availableItems.toLocaleString()} on</span>
                  )}
                </Link>
                <span aria-hidden="true">·</span>
                <Link
                  href={menuHref({ brandCode: brand.code, availability: "unavailable" })}
                  aria-label={`Unavailable items for ${brand.name}, ${reading}`}
                  className="group flex items-center gap-1 rounded-md px-1.5 py-1 transition-colors duration-150 ease-out hover:bg-surface-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ink-muted"
                >
                  {menuLoading ? (
                    <SkeletonBar className="h-4 w-12 motion-safe:animate-pulse" />
                  ) : menuError || unavailableItems === null ? (
                    <span>—</span>
                  ) : (
                    <span className={cn("tabular-nums", off ? "font-semibold text-primary-ink" : undefined)}>
                      {unavailableItems.toLocaleString()} off
                    </span>
                  )}
                  <ChevronRight
                    className="size-3.5 transition-colors duration-150 ease-out group-hover:text-ink motion-safe:transition-[color,transform] motion-safe:group-hover:translate-x-0.5"
                    aria-hidden="true"
                  />
                </Link>
              </span>
            </div>
          </li>
        );
      })}
    </ul>
  );
}

type BrandOperationsSectionProps =
  | {
      mode: "operations";
      rows: BrandOperationRow[];
      brandsLoading: boolean;
      brandsError: string | null;
      menuLoading: boolean;
      menuError: boolean;
      onRetry: () => void;
      /** "rows" stacks one short line per brand for a side column; "cards" (default) for a full-width band. */
      layout?: "cards" | "rows";
    }
  | {
      mode: "recipes";
      rows: BrandRecipeRow[];
      brandsLoading: boolean;
      brandsError: string | null;
      onRetry: () => void;
    };

export default function BrandOperationsSection(props: BrandOperationsSectionProps) {
  const { brandsLoading, brandsError, onRetry } = props;
  const asRows = props.mode === "operations" && props.layout === "rows";

  return (
    <section aria-labelledby="workspace-brands-heading" className="space-y-2">
      <h2 id="workspace-brands-heading" className="text-base font-semibold tracking-tight text-ink">
        Your brands
      </h2>

      {brandsLoading && asRows ? (
        <div aria-busy="true" aria-label="Loading brands" className="divide-y divide-hairline rounded-xl border border-hairline bg-card px-3">
          {["w-28", "w-32", "w-24"].map((width, i) => (
            <div key={i} aria-hidden="true" className="flex min-h-12 items-center justify-between gap-4 py-2.5">
              <SkeletonBar className={`my-0 h-5 rounded-md ${width}`} />
              <div className="flex items-center gap-4">
                <SkeletonBar className="my-0 w-16" />
                <SkeletonBar className="my-0 w-16 opacity-75" />
              </div>
            </div>
          ))}
        </div>
      ) : brandsLoading ? (
        <div
          aria-busy="true"
          aria-label="Loading brands"
          className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,13.5rem),1fr))] gap-3"
        >
          {Array.from({ length: 3 }, (_, i) => (
            <div key={i} aria-hidden="true" className="space-y-2.5 rounded-xl border border-hairline bg-card px-4 py-3">
              <div className="flex h-20 items-center justify-center">
                <span className="block h-11 w-32 rounded-lg skeleton-shimmer" />
              </div>
              <div className="grid grid-cols-2 gap-4 border-t border-hairline pt-2.5">
                <div className="space-y-1.5">
                  <SkeletonBar className="my-0 h-3 w-20 opacity-75" />
                  <SkeletonBar className="my-0 h-6 w-10 rounded-md" />
                </div>
                <div className="space-y-1.5">
                  <SkeletonBar className="my-0 h-3 w-20 opacity-75" />
                  <SkeletonBar className="my-0 h-6 w-10 rounded-md" />
                </div>
              </div>
            </div>
          ))}
        </div>
      ) : brandsError && props.rows.length === 0 ? (
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-hairline bg-card px-5 py-4 text-sm">
          <span className="text-danger-ink">{brandsError}</span>
          <button
            type="button"
            onClick={onRetry}
            className="min-h-11 rounded-lg border border-hairline px-3 text-sm font-medium text-ink transition-[color,background-color,transform] duration-150 ease-out hover:bg-surface-hover focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ink-muted motion-safe:active:scale-[0.97]"
          >
            Try again
          </button>
        </div>
      ) : props.rows.length === 0 ? (
        <div className="rounded-xl border border-hairline bg-card px-5 py-6 text-sm text-ink-muted">
          No restaurant brands are available.
        </div>
      ) : props.mode === "operations" && asRows ? (
        <BrandRows rows={props.rows} menuLoading={props.menuLoading} menuError={props.menuError} />
      ) : (
        <div className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,13.5rem),1fr))] gap-3">
          {props.mode === "operations"
            ? props.rows.map((row) => (
                <BrandCard key={row.brand.id} brand={row.brand}>
                  <MetricLink
                    label="Available items"
                    brandName={row.brand.name}
                    value={row.availableItems}
                    href={menuHref({ brandCode: row.brand.code, availability: "available" })}
                    isLoading={props.menuLoading}
                    isError={props.menuError}
                  />
                  <MetricLink
                    label="Unavailable items"
                    brandName={row.brand.name}
                    value={row.unavailableItems}
                    href={menuHref({ brandCode: row.brand.code, availability: "unavailable" })}
                    isLoading={props.menuLoading}
                    isError={props.menuError}
                    highlightIfPositive
                  />
                </BrandCard>
              ))
            : props.rows.map((row) => (
                <BrandCard key={row.brand.id} brand={row.brand}>
                  <MetricLink
                    label="Active"
                    brandName={row.brand.name}
                    value={row.active}
                    href={recipesHref({ brandCode: row.brand.code, status: "active" })}
                    isLoading={row.isLoading}
                    isError={row.isError}
                  />
                  <MetricLink
                    label="Inactive"
                    brandName={row.brand.name}
                    value={row.inactive}
                    href={recipesHref({ brandCode: row.brand.code, status: "inactive" })}
                    isLoading={row.isLoading}
                    isError={row.isError}
                  />
                </BrandCard>
              ))}
        </div>
      )}
    </section>
  );
}
