import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import { COL, columnCount } from "../../utils/table-columns";
import MenuSkeletonRow from "../molecules/menu-skeleton-row";

/** Route-level Suspense fallback for /dashboard/menu using the real table headers and skeleton rows. */
export function MenuPageSkeleton() {
  return (
    <TablePageSkeleton
      title="Menu & availability"
      loadingLabel="Loading menu items…"
      actionWidth="w-36"
      filterLayout="menu"
      columnCount={columnCount(true)}
      skeletonRow={(i) => <MenuSkeletonRow index={i} showBrand />}
      head={
        <>
          <DataTableHead className={COL.item}>Item</DataTableHead>
          <DataTableHead className={`hidden md:table-cell ${COL.brand}`}>Brand</DataTableHead>
          <DataTableHead className={`hidden text-right md:table-cell ${COL.price}`}>Base price</DataTableHead>
          <DataTableHead className={`hidden xl:table-cell ${COL.channels}`}>Channels</DataTableHead>
          <DataTableHead className={`w-px ${COL.availability}`}>Availability</DataTableHead>
          <DataTableHead className={`w-px ${COL.view}`}>
            <span className="sr-only">Actions</span>
          </DataTableHead>
        </>
      }
    />
  );
}

/** Header placeholder inside MenuItemDetailModal while a deep-linked ?item=CODE loads. */
export function MenuItemDetailHeaderSkeleton() {
  return (
    <div aria-hidden="true" className="flex min-w-0 items-center gap-3.5">
      <span className="size-12 shrink-0 rounded-md skeleton-shimmer" />
      <div className="flex min-w-0 flex-col gap-1.5">
        <span className="block h-5 w-44 rounded-md skeleton-shimmer" />
        <SkeletonBar className="my-0 w-28 opacity-75" />
        <SkeletonBar className="my-0 h-3 w-32 opacity-75" />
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
      <div aria-hidden="true">
        {/* Availability strip */}
        <div className="mb-4 flex h-11 items-center justify-between rounded-lg bg-surface-hover/70 px-3">
          <SkeletonBar className="my-0 w-36" />
          <span className="block h-6 w-11 rounded-full skeleton-shimmer" />
        </div>

        {/* Detail rows: Base price, Serving, Recipe */}
        <div className="divide-y divide-hairline">
          {["w-20", "w-32", "w-40"].map((width, index) => (
            <div
              key={index}
              className="grid grid-cols-[7.5rem_minmax(0,1fr)] items-baseline gap-x-4 py-3 sm:grid-cols-[9rem_minmax(0,1fr)]"
            >
              <SkeletonBar className="w-16 opacity-75" />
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
                <SkeletonBar className="w-14 opacity-75" />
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
                <SkeletonBar className="w-14 opacity-75" />
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
