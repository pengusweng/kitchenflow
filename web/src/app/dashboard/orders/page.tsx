import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import RequireRole from "@/src/features/auth/components/require-role";
import { ORDER_ROLES } from "@/src/features/auth/utils/webRoles";
import OrderSkeletonRow from "@/src/features/orders/components/molecules/order-skeleton-row";
import OrdersPage from "@/src/features/orders/containers/orders";
import { CLUSTER, COL, COLUMN_COUNT } from "@/src/features/orders/utils/table-columns";

// Reads ?q, ?from, ?to, ?dates, ?payment, ?status, ?order from the URL.
export default function Orders() {
  return (
    <RequireRole
      roles={ORDER_ROLES}
      title="Orders"
      heading="Only supervisors and superadmins can view orders"
      body="Ask a supervisor if you need the details of an order."
      fallback={
        <TablePageSkeleton
          title="Orders"
          loadingLabel="Loading orders…"
          filterLayout="dates-chips"
          columnCount={COLUMN_COUNT}
          skeletonRow={(i) => <OrderSkeletonRow index={i} />}
          head={
            <>
              <DataTableHead className={COL.code}>Order code</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.date}`}>Order date</DataTableHead>
              <DataTableHead className={`${CLUSTER} hidden md:table-cell ${COL.channel}`}>Channel</DataTableHead>
              <DataTableHead className={`w-px ${COL.status}`}>Status</DataTableHead>
              <DataTableHead className={`hidden w-px md:table-cell ${COL.payment}`}>Payment</DataTableHead>
              <DataTableHead className={`w-px text-right ${COL.total}`}>Total</DataTableHead>
              <DataTableHead className={`w-px ${COL.view}`}>
                <span className="sr-only">Actions</span>
              </DataTableHead>
            </>
          }
        />
      }
    >
      <OrdersPage />
    </RequireRole>
  );
}
