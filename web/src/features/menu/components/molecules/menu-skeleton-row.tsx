import { TableCell, TableRow } from "@/components/ui/table";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";

// Varied widths so a stack of rows reads as a list, not a grid.
const WIDTHS = [
  { name: "w-36", brand: "w-24" },
  { name: "w-28", brand: "w-32" },
  { name: "w-44", brand: "w-28" },
  { name: "w-32", brand: "w-24" },
];

export default function MenuSkeletonRow({ index, showBrand }: { index: number; showBrand: boolean }) {
  const w = WIDTHS[index % WIDTHS.length];
  return (
    <TableRow aria-hidden="true" className="border-hairline hover:bg-transparent">
      <TableCell className="px-3 py-2.5 md:px-4">
        <div className="flex items-center gap-3">
          <span className="size-10 shrink-0 rounded-md skeleton-shimmer" />
          <div className="flex flex-col gap-0.5">
            <SkeletonBar className={w.name} />
            <SkeletonBar className="h-3 w-24 opacity-75" />
          </div>
        </div>
      </TableCell>
      {showBrand ? (
        <TableCell className="hidden px-4 py-2.5 md:table-cell">
          <SkeletonBar className={w.brand} />
        </TableCell>
      ) : null}
      <TableCell className="hidden px-4 py-2.5 md:table-cell">
        <SkeletonBar className="ml-auto w-16" />
      </TableCell>
      <TableCell className="hidden px-4 py-2.5 xl:table-cell">
        <span className="block h-6 w-32 rounded-md skeleton-shimmer" />
      </TableCell>
      <TableCell className="px-3 py-2.5 md:px-4">
        <span className="block h-6 w-28 rounded-full skeleton-shimmer" />
      </TableCell>
      <TableCell className="py-2.5 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <div className="flex justify-end gap-0.5">
          {[0, 1, 2].map((slot) => (
            <span key={slot} className="size-8 shrink-0 rounded-md skeleton-shimmer pointer-coarse:size-11" />
          ))}
        </div>
      </TableCell>
    </TableRow>
  );
}
