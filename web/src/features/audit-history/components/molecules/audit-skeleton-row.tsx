import { TableCell, TableRow } from "@/components/ui/table";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import { CLUSTER } from "../../utils/table-columns";

// Varied widths so a stack of rows reads as a list, not a grid.
const WIDTHS = [
  { actor: "w-32", action: "w-40" },
  { actor: "w-28", action: "w-32" },
  { actor: "w-36", action: "w-44" },
  { actor: "w-24", action: "w-36" },
];

export default function AuditSkeletonRow({ index }: { index: number }) {
  const w = WIDTHS[index % WIDTHS.length];
  return (
    <TableRow aria-hidden="true" className="border-hairline hover:bg-transparent">
      <TableCell className="px-3 py-3 md:px-4">
        <div className="flex flex-col gap-0.5">
          <SkeletonBar className="w-36" />
          <SkeletonBar className={`h-3 opacity-75 md:hidden ${w.actor}`} />
          <SkeletonBar className={`h-3 opacity-75 md:hidden ${w.action}`} />
        </div>
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <SkeletonBar className={w.actor} />
      </TableCell>
      <TableCell className={`hidden px-4 py-3 md:table-cell ${CLUSTER}`}>
        <SkeletonBar className={w.action} />
      </TableCell>
      <TableCell className="px-3 py-3 md:px-4">
        <span className="block h-6 w-20 rounded-full skeleton-shimmer" />
      </TableCell>
      <TableCell className="py-3 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <span className="ml-auto block size-8 rounded-md skeleton-shimmer pointer-coarse:size-11" />
      </TableCell>
    </TableRow>
  );
}
