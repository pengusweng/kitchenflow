import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import RequireRole from "@/src/features/auth/components/require-role";
import { STAFF_ACCOUNT_ROLES } from "@/src/features/auth/utils/webRoles";
import StaffSkeletonRow from "@/src/features/staff/components/molecules/staff-skeleton-row";
import StaffAccounts from "@/src/features/staff/containers/staff-accounts";
import { CLUSTER, COL, COLUMN_COUNT } from "@/src/features/staff/utils/table-columns";

// Reads ?q, ?status, ?role, ?sort, ?staff from the URL.
export default function Staff() {
  return (
    <RequireRole
      roles={STAFF_ACCOUNT_ROLES}
      title="Staff accounts"
      heading="Only superadmins can manage staff accounts"
      body="Ask a superadmin if an account needs to be created, edited, or deactivated."
      fallback={
        <TablePageSkeleton
          title="Staff accounts"
          loadingLabel="Loading staff accounts…"
          actionWidth="w-32"
          filterLayout="search-chips"
          selectCount={1}
          columnCount={COLUMN_COUNT}
          skeletonRow={(i) => <StaffSkeletonRow index={i} />}
          head={
            <>
              <DataTableHead className={COL.name}>Name</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.username}`}>Username</DataTableHead>
              <DataTableHead className={`${CLUSTER} hidden md:table-cell ${COL.role}`}>Role</DataTableHead>
              <DataTableHead className={`w-px ${COL.status}`}>Status</DataTableHead>
              <DataTableHead className={`w-px ${COL.view}`}>
                <span className="sr-only">Actions</span>
              </DataTableHead>
            </>
          }
        />
      }
    >
      {(user) => <StaffAccounts currentUserId={user.user_id} />}
    </RequireRole>
  );
}
