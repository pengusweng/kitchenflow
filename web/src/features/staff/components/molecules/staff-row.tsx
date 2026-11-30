import { Ban, Eye, Pencil } from "lucide-react";
import { TableCell, TableRow } from "@/components/ui/table";
import IconAction from "@/src/components/ui/atoms/icon-action";
import type { StaffMember } from "../../utils/staff";
import { CLUSTER } from "../../utils/table-columns";
import StatusBadge from "../atoms/status-badge";

type StaffRowProps = {
  member: StaffMember;
  /** Your own account: no Deactivate, so a stray click can't lock you out. */
  isSelf?: boolean;
  onView: (member: StaffMember) => void;
  onEdit: (member: StaffMember) => void;
  onDeactivate: (member: StaffMember) => void;
};

// Keeps an inactive row's eye lined up with the active rows' eyes.
function Slot() {
  return <span aria-hidden="true" className="size-8 shrink-0 pointer-coarse:size-11" />;
}

export default function StaffRow({ member, isSelf = false, onView, onEdit, onDeactivate }: StaffRowProps) {
  // The API only edits and deactivates active accounts, and can't reactivate.
  const active = member.status === "active";
  return (
    <TableRow className="border-hairline hover:bg-surface-hover/50">
      <TableCell className="px-3 py-3 whitespace-normal md:px-4 md:whitespace-nowrap xl:whitespace-normal">
        <div className="flex flex-col gap-0.5">
          <span className="font-semibold text-ink">{member.name}</span>
          {/* Narrow screens drop the Username and Role columns; both ride along here instead. */}
          <span className="text-ink-muted md:hidden">{member.username}</span>
          <span className="text-ink-muted md:hidden">{member.role}</span>
        </div>
      </TableCell>
      <TableCell className="hidden px-4 py-3 text-ink-muted md:table-cell xl:break-all xl:whitespace-normal">
        {member.username}
      </TableCell>
      <TableCell className={`hidden px-4 py-3 text-ink md:table-cell xl:whitespace-normal ${CLUSTER}`}>
        {member.role}
      </TableCell>
      <TableCell className="px-3 py-3 md:px-4">
        <StatusBadge status={member.status} />
      </TableCell>
      <TableCell className="py-2 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <div className="flex items-center justify-end gap-0.5">
          <IconAction icon={Eye} tooltip="View" label={`View ${member.name}`} onClick={() => onView(member)} />
          {active ? (
            <>
              <IconAction icon={Pencil} tooltip="Edit" label={`Edit ${member.name}`} onClick={() => onEdit(member)} />
              {isSelf ? (
                <Slot />
              ) : (
                <IconAction
                  icon={Ban}
                  tooltip="Deactivate"
                  label={`Deactivate ${member.name}`}
                  onClick={() => onDeactivate(member)}
                  tone="danger"
                />
              )}
            </>
          ) : (
            <>
              <Slot />
              <Slot />
            </>
          )}
        </div>
      </TableCell>
    </TableRow>
  );
}
