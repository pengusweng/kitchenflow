import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import RequireRole from "@/src/features/auth/components/require-role";
import { AUDIT_ROLES } from "@/src/features/auth/utils/webRoles";
import AuditSkeletonRow from "@/src/features/audit-history/components/molecules/audit-skeleton-row";
import AuditHistoryPage from "@/src/features/audit-history/containers/audit-history";
import { CLUSTER, COL, COLUMN_COUNT } from "@/src/features/audit-history/utils/table-columns";

// Reads ?q, ?outcome, ?action, ?from, ?to, ?entry from the URL.
export default function AuditHistory() {
  return (
    <RequireRole
      roles={AUDIT_ROLES}
      title="Audit history"
      heading="Only superadmins can view audit history"
      body="Ask a superadmin if you need to know who changed something."
      fallback={
        <TablePageSkeleton
          title="Audit history"
          loadingLabel="Loading audit history…"
          filterLayout="dates-chips"
          columnCount={COLUMN_COUNT}
          skeletonRow={(i) => <AuditSkeletonRow index={i} />}
          head={
            <>
              <DataTableHead className={COL.time}>Time</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.actor}`}>Actor</DataTableHead>
              <DataTableHead className={`${CLUSTER} hidden md:table-cell ${COL.action}`}>Action</DataTableHead>
              <DataTableHead className={`w-px ${COL.outcome}`}>Outcome</DataTableHead>
              <DataTableHead className={`w-px ${COL.view}`}>
                <span className="sr-only">Actions</span>
              </DataTableHead>
            </>
          }
        />
      }
    >
      <AuditHistoryPage />
    </RequireRole>
  );
}
