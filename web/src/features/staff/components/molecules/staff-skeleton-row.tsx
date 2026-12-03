import { TableCell, TableRow } from "@/components/ui/table";
import { CLUSTER } from "../../utils/table-columns";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";

// Varied widths so a stack of rows reads as a list of names, not a grid.
const WIDTHS = [
  { name: "w-40", username: "w-28", role: "w-20" },
  { name: "w-32", username: "w-24", role: "w-24" },
  { name: "w-48", username: "w-32", role: "w-16" },
  { name: "w-36", username: "w-20", role: "w-24" },
];

export default function StaffSkeletonRow({ index }: { index: number }) {
  const w = WIDTHS[index % WIDTHS.length];
  return (
    <TableRow aria-hidden="true" className="border-hairline hover:bg-transparent">
      <TableCell className="px-3 py-3 md:px-4">
        <div className="flex flex-col gap-0.5">
          <SkeletonBar className={w.name} />
          <SkeletonBar className={`h-3 opacity-75 md:hidden ${w.username}`} />
          <SkeletonBar className={`h-3 opacity-75 md:hidden ${w.role}`} />
        </div>
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <SkeletonBar className={w.username} />
      </TableCell>
      <TableCell className={`hidden px-4 py-3 md:table-cell ${CLUSTER}`}>
        <SkeletonBar className={w.role} />
      </TableCell>
      <TableCell className="px-3 py-3 md:px-4">
        <span className="block h-6 w-20 rounded-full skeleton-shimmer" />
      </TableCell>
      <TableCell className="py-2 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <div className="flex justify-end gap-0.5">
          {[0, 1, 2].map((slot) => (
            <span key={slot} className="block size-8 rounded-md skeleton-shimmer pointer-coarse:size-11" />
          ))}
        </div>
      </TableCell>
    </TableRow>
  );
}
