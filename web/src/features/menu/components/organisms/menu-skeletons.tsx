import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";

const MENU_ROWS = [
  { name: "w-36", brand: "w-24" },
  { name: "w-28", brand: "w-32" },
  { name: "w-44", brand: "w-28" },
  { name: "w-32", brand: "w-24" },
  { name: "w-40", brand: "w-28" },
  { name: "w-32", brand: "w-20" },
];

const BRAND_CHIP_WIDTHS = ["w-24", "w-32", "w-36", "w-32"];
const AVAILABILITY_CHIP_WIDTHS = ["w-20", "w-24", "w-28"];

/** Route-level Suspense fallback for /dashboard/menu matching the real page geometry. */
export function MenuPageSkeleton() {
  return (
    <section aria-busy="true" aria-label="Loading Menu & availability">
      <p className="sr-only" role="status">
        Loading menu items…
      </p>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <PageTitle>Menu & availability</PageTitle>
        <span aria-hidden="true" className="block h-10 w-36 rounded-lg bg-ink/8 motion-safe:animate-pulse" />
      </div>

      {/* Matches MenuFilterBar's 3-row card: search + status, brand chips, availability chips. */}
      <div
        aria-hidden="true"
        className="mt-6 flex flex-col gap-3 rounded-xl border border-hairline bg-card p-3 motion-safe:animate-pulse md:px-4"
      >
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:gap-x-4">
          <span className="block h-10 w-full rounded-lg bg-ink/8 sm:min-w-72 sm:flex-1 md:max-w-sm" />
          <span className="block h-10 w-full rounded-lg bg-ink/8 sm:w-44" />
        </div>
        <div className="flex flex-wrap gap-2 border-t border-hairline pt-3">
          {BRAND_CHIP_WIDTHS.map((width, index) => (
            <span key={index} className={`block h-9 rounded-full bg-ink/8 ${width}`} />
          ))}
        </div>
        <div className="flex flex-wrap gap-2">
          {AVAILABILITY_CHIP_WIDTHS.map((width, index) => (
            <span key={index} className={`block h-9 rounded-full bg-ink/6 ${width}`} />
          ))}
        </div>
      </div>

      <div aria-hidden="true" className="mt-4 overflow-hidden rounded-xl border border-hairline bg-card">
        <div className="h-11 border-b border-hairline bg-surface-hover" />
        <div className="divide-y divide-hairline motion-safe:animate-pulse">
          {MENU_ROWS.map((row, index) => (
            <div key={index} className="flex items-center gap-4 px-3 py-2.5 md:px-4">
              <div className="flex min-w-0 flex-1 items-center gap-3">
                <span className="size-10 shrink-0 rounded-md bg-ink/8" />
                <div className="min-w-0 space-y-1">
                  <SkeletonBar className={row.name} />
                  <SkeletonBar className="w-24 bg-ink/6" />
                </div>
              </div>
              <div className="hidden w-36 md:block">
                <SkeletonBar className={row.brand} />
              </div>
              <div className="hidden w-20 md:block">
                <SkeletonBar className="ml-auto w-16" />
              </div>
              <span className="hidden h-6 w-32 shrink-0 rounded-sm bg-ink/8 xl:block" />
              <span className="block h-6 w-28 shrink-0 rounded-full bg-ink/8" />
              <div className="flex shrink-0 gap-0.5">
                {[0, 1, 2].map((slot) => (
                  <span key={slot} className="size-8 shrink-0 rounded-md bg-ink/8 pointer-coarse:size-11" />
                ))}
              </div>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}

/** Header placeholder inside MenuItemDetailModal while a deep-linked ?item=CODE loads. */
export function MenuItemDetailHeaderSkeleton() {
  return (
    <div aria-hidden="true" className="flex min-w-0 items-center gap-3.5 motion-safe:animate-pulse">
      <span className="size-12 shrink-0 rounded-md bg-ink/8" />
      <div className="flex min-w-0 flex-col gap-1.5">
        <span className="block h-5 w-44 rounded-full bg-ink/8" />
        <SkeletonBar className="w-28 bg-ink/6" />
        <SkeletonBar className="h-3 w-32 bg-ink/6" />
      </div>
    </div>
  );
}

/** Body placeholder inside MenuItemDetailModal matching availability strip, detail rows, channels, and modifiers. */
export function MenuItemDetailBodySkeleton() {
  return (
    <div aria-busy="true" className="overflow-y-auto overscroll-contain px-6 pt-4 pb-6">
      <p className="sr-only" role="status">
        Loading menu item…
      </p>
      <div aria-hidden="true" className="motion-safe:animate-pulse">
        {/* Availability strip */}
        <div className="mb-4 flex h-11 items-center justify-between rounded-lg bg-ink/6 px-3">
          <SkeletonBar className="w-36" />
          <span className="block h-6 w-11 rounded-full bg-ink/8" />
        </div>

        {/* Detail rows: Base price, Serving, Recipe */}
        <div className="divide-y divide-hairline">
          {["w-20", "w-32", "w-40"].map((width, index) => (
            <div
              key={index}
              className="grid grid-cols-[7.5rem_minmax(0,1fr)] items-baseline gap-x-4 py-3 sm:grid-cols-[9rem_minmax(0,1fr)]"
            >
              <SkeletonBar className="w-16 bg-ink/6" />
              <SkeletonBar className={width} />
            </div>
          ))}
        </div>

        {/* Channels list */}
        <div className="mt-5">
          <SkeletonBar className="mb-2 w-20" />
          <div className="divide-y divide-hairline border-t border-hairline">
            {["w-24", "w-28", "w-20"].map((width, index) => (
              <div key={index} className="flex items-center justify-between gap-4 py-2.5">
                <SkeletonBar className={width} />
                <SkeletonBar className="w-14 bg-ink/6" />
              </div>
            ))}
          </div>
        </div>

        {/* Modifiers list */}
        <div className="mt-5">
          <SkeletonBar className="mb-2 w-20" />
          <div className="divide-y divide-hairline border-t border-hairline">
            {["w-32", "w-28"].map((width, index) => (
              <div key={index} className="flex items-center justify-between gap-4 py-2.5">
                <SkeletonBar className={width} />
                <SkeletonBar className="w-14 bg-ink/6" />
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
