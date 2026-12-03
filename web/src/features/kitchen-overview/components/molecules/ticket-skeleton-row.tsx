import { TableCell, TableRow } from "@/components/ui/table";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";

const STAGE_WIDTHS = ["w-24", "w-28", "w-20", "w-24"];

export default function TicketSkeletonRow({ index = 0 }: { index?: number }) {
  const stage = STAGE_WIDTHS[index % STAGE_WIDTHS.length];
  return (
    <TableRow aria-hidden="true" className="border-hairline hover:bg-transparent">
      <TableCell className="px-3 py-2.5 md:px-4">
        <span className="flex flex-col gap-1">
          <SkeletonBar className="w-14" />
          <SkeletonBar className="h-3 w-20 opacity-75" />
        </span>
      </TableCell>
      <TableCell className="hidden px-4 py-2.5 sm:table-cell">
        <span className={`block h-6 rounded-full skeleton-shimmer ${stage}`} />
      </TableCell>
      <TableCell className="px-3 py-2.5 md:px-4">
        <span className="flex items-center gap-3">
          <SkeletonBar className="w-10" />
          <span className="block h-1.5 min-w-12 flex-1 rounded-full skeleton-shimmer" />
        </span>
      </TableCell>
      <TableCell className="hidden px-4 py-2.5 lg:table-cell">
        <SkeletonBar className="w-16" />
      </TableCell>
      <TableCell className="py-2.5 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <span className="ml-auto block h-8 w-16 rounded-md skeleton-shimmer" />
      </TableCell>
    </TableRow>
  );
}
