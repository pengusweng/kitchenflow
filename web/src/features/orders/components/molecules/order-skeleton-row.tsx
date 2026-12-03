import { TableCell, TableRow } from "@/components/ui/table";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import { CLUSTER } from "../../utils/table-columns";

// Varied widths so a stack of rows reads as a list, not a grid.
const CHANNEL_WIDTHS = ["w-16", "w-20", "w-16", "w-20"];

export default function OrderSkeletonRow({ index }: { index: number }) {
  const channel = CHANNEL_WIDTHS[index % CHANNEL_WIDTHS.length];
  return (
    <TableRow aria-hidden="true" className="border-hairline hover:bg-transparent">
      <TableCell className="px-3 py-3 md:px-4">
        <div className="flex flex-col gap-0.5">
          <SkeletonBar className="w-20" />
          <SkeletonBar className="h-3 w-40 opacity-75 md:hidden" />
          <SkeletonBar className={`h-3 opacity-75 md:hidden ${channel}`} />
        </div>
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <SkeletonBar className="w-36" />
      </TableCell>
      <TableCell className={`hidden px-4 py-3 md:table-cell ${CLUSTER}`}>
        <SkeletonBar className={channel} />
      </TableCell>
      <TableCell className="px-3 py-3 md:px-4">
        <span className="block h-6 w-24 rounded-full skeleton-shimmer" />
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <SkeletonBar className="w-14" />
      </TableCell>
      <TableCell className="px-3 py-3 md:px-4">
        <SkeletonBar className="ml-auto w-16" />
      </TableCell>
      <TableCell className="py-3 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <span className="ml-auto block h-8 w-16 rounded-md skeleton-shimmer" />
      </TableCell>
    </TableRow>
  );
}
