import type { ReactNode } from "react";
import { DataTable, DataTableHead } from "@/src/components/ui/organisms/data-table";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";

type FilterBarLayout =
  | "selects"
  | "chips"
  | "menu"
  | "search-chips"
  | "dates-chips";

type TablePageSkeletonProps = {
  title: string;
  /** Accessible status message announced while the route shell loads. */
  loadingLabel?: string;
  /** Primary action button width on the top right (e.g. "w-32"), omitted on read-only pages. */
  actionWidth?: string;
  /** Matches the page's real filter card structure so nothing shifts on hydration. */
  filterLayout?: FilterBarLayout;
  /** Number of select controls in the top filter row (default 2 for "selects"). */
  selectCount?: number;
  columnCount: number;
  head: ReactNode;
  skeletonRow: (index: number) => ReactNode;
  rows?: number;
};

function FilterCardSkeleton({
  layout,
  selectCount = 2,
}: {
  layout: FilterBarLayout;
  selectCount?: number;
}) {
  if (layout === "menu") {
    return (
      <div
        aria-hidden="true"
        className="mt-6 flex flex-col gap-3 rounded-xl border border-hairline bg-card p-3 md:px-4"
      >
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:gap-x-4">
          <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:min-w-72 sm:flex-1 md:max-w-sm" />
          <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:w-44" />
        </div>
        <div className="flex flex-wrap gap-2 border-t border-hairline pt-3">
          {["w-24", "w-32", "w-36", "w-32"].map((width, i) => (
            <span key={i} className={`block h-9 rounded-full skeleton-shimmer ${width}`} />
          ))}
        </div>
        <div className="flex flex-wrap gap-2">
          {["w-20", "w-24", "w-28"].map((width, i) => (
            <span key={i} className={`block h-9 rounded-full skeleton-shimmer opacity-75 ${width}`} />
          ))}
        </div>
      </div>
    );
  }

  if (layout === "dates-chips") {
    return (
      <div
        aria-hidden="true"
        className="mt-6 flex flex-col gap-3 rounded-xl border border-hairline bg-card p-3 md:px-4"
      >
        <div className="flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-center sm:gap-x-4">
          <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:min-w-64 sm:flex-1 md:max-w-sm" />
          <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:w-44" />
          <div className="flex items-center gap-2">
            <span className="block h-10 w-36 rounded-lg skeleton-shimmer" />
            <span className="block h-10 w-36 rounded-lg skeleton-shimmer" />
          </div>
        </div>
        <div className="flex flex-wrap gap-2 border-t border-hairline pt-3">
          {["w-20", "w-24", "w-24", "w-28"].map((width, i) => (
            <span key={i} className={`block h-9 rounded-full skeleton-shimmer ${width}`} />
          ))}
        </div>
      </div>
    );
  }

  if (layout === "search-chips") {
    return (
      <div
        aria-hidden="true"
        className="mt-6 flex flex-col gap-3 rounded-xl border border-hairline bg-card p-3 md:px-4"
      >
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:gap-x-4">
          <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:min-w-72 sm:flex-1 md:max-w-sm" />
          {selectCount > 0 ? (
            <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:w-44" />
          ) : null}
        </div>
        <div className="flex flex-wrap gap-2 border-t border-hairline pt-3">
          {["w-20", "w-24", "w-24"].map((width, i) => (
            <span key={i} className={`block h-9 rounded-full skeleton-shimmer ${width}`} />
          ))}
        </div>
      </div>
    );
  }

  if (layout === "chips") {
    return (
      <div
        aria-hidden="true"
        className="mt-6 flex flex-col gap-3 rounded-xl border border-hairline bg-card p-3 md:px-4 xl:flex-row xl:items-center xl:gap-x-4"
      >
        <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:w-44" />
        <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:min-w-64 sm:flex-1 md:max-w-sm" />
        <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:w-44" />
      </div>
    );
  }

  return (
    <div
      aria-hidden="true"
      className="mt-6 flex flex-col gap-3 rounded-xl border border-hairline bg-card p-3 md:px-4 xl:flex-row xl:items-center xl:gap-x-4"
    >
      <span className="block h-10 w-full rounded-lg skeleton-shimmer sm:min-w-72 sm:flex-1 md:max-w-sm" />
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:gap-x-4">
        {Array.from({ length: selectCount }, (_, i) => (
          <span key={i} className="block h-10 w-full rounded-lg skeleton-shimmer sm:w-48" />
        ))}
      </div>
    </div>
  );
}

/**
 * Shared route-level table page skeleton: renders the real PageTitle, a
 * structure-matched filter card, and a real DataTable with real column headers
 * and skeleton rows so every list route looks like its actual table on frame 1.
 */
export default function TablePageSkeleton({
  title,
  loadingLabel = `Loading ${title.toLowerCase()}…`,
  actionWidth,
  filterLayout = "selects",
  selectCount,
  columnCount,
  head,
  skeletonRow,
  rows = 8,
}: TablePageSkeletonProps) {
  return (
    <section aria-busy="true" aria-label={`Loading ${title}`}>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <PageTitle>{title}</PageTitle>
        {actionWidth ? (
          <span aria-hidden="true" className={`block h-10 rounded-lg skeleton-shimmer ${actionWidth}`} />
        ) : null}
      </div>

      <FilterCardSkeleton layout={filterLayout} selectCount={selectCount} />

      <DataTable
        label={title}
        columnCount={columnCount}
        loading
        loadingLabel={loadingLabel}
        skeletonRows={rows}
        skeletonRow={skeletonRow}
        head={head}
        rows={[]}
      />
    </section>
  );
}

export { DataTableHead };
