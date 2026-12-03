import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import RequireRole from "@/src/features/auth/components/require-role";
import { KITCHEN_ROLES } from "@/src/features/auth/utils/webRoles";
import TicketSkeletonRow from "@/src/features/kitchen-overview/components/molecules/ticket-skeleton-row";
import KitchenOverviewPage from "@/src/features/kitchen-overview/containers/kitchen-overview";
import { COL, COLUMN_COUNT } from "@/src/features/kitchen-overview/utils/table-columns";

// Reads ?brand, ?stage, ?day, ?ticket from the URL.
export default function KitchenOverview() {
  return (
    <RequireRole
      roles={KITCHEN_ROLES}
      title="Kitchen overview"
      heading="Only supervisors, kitchen heads and superadmins can view the kitchen"
      body="Ask a kitchen head how a ticket is coming along."
      fallback={
        <TablePageSkeleton
          title="Kitchen overview"
          loadingLabel="Loading tickets…"
          filterLayout="chips"
          columnCount={COLUMN_COUNT}
          skeletonRow={(i) => <TicketSkeletonRow index={i} />}
          head={
            <>
              <DataTableHead className={COL.ticket}>Ticket</DataTableHead>
              <DataTableHead className={`hidden sm:table-cell ${COL.stage}`}>Stage</DataTableHead>
              <DataTableHead className={COL.sinceSent}>Since order sent</DataTableHead>
              <DataTableHead className={`hidden lg:table-cell ${COL.created}`}>Created</DataTableHead>
              <DataTableHead className={`w-px ${COL.view}`}>
                <span className="sr-only">Actions</span>
              </DataTableHead>
            </>
          }
        />
      }
    >
      <KitchenOverviewPage />
    </RequireRole>
  );
}
