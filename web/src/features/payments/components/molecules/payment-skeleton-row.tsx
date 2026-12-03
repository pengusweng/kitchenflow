import { TableCell, TableRow } from "@/components/ui/table";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";

// Varied widths so a stack of rows reads as a list, not a grid.
const NAME_WIDTHS = ["w-28", "w-24", "w-32", "w-20"];

// Same lines per cell as a real row at every width, so nothing jumps when data arrives.
export default function PaymentSkeletonRow({ index }: { index: number }) {
  const name = NAME_WIDTHS[index % NAME_WIDTHS.length];
  return (
    <TableRow aria-hidden="true" className="border-hairline hover:bg-transparent">
      <TableCell className="px-3 py-3 md:px-4">
        <div className="flex flex-col gap-0.5">
          <SkeletonBar className="w-16" />
          <SkeletonBar className="h-3 w-28 opacity-75 md:hidden" />
        </div>
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <SkeletonBar className="w-20" />
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <SkeletonBar className="w-16" />
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <span className="block h-6 w-16 rounded-full skeleton-shimmer" />
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <SkeletonBar className={name} />
      </TableCell>
      <TableCell className="px-3 py-3 md:px-4">
        <SkeletonBar className="ml-auto w-20" />
      </TableCell>
      <TableCell className="py-3 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <span className="ml-auto block h-8 w-16 rounded-md skeleton-shimmer" />
      </TableCell>
    </TableRow>
  );
}
