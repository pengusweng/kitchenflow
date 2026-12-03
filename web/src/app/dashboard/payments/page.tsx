import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import RequireRole from "@/src/features/auth/components/require-role";
import { PAYMENT_ROLES } from "@/src/features/auth/utils/webRoles";
import PaymentSkeletonRow from "@/src/features/payments/components/molecules/payment-skeleton-row";
import PaymentsPage from "@/src/features/payments/containers/payments";
import { COL, COLUMN_COUNT } from "@/src/features/payments/utils/table-columns";

// Reads ?q, ?method, ?status, ?from, ?to, ?dates, ?sort, ?payment from the URL.
export default function Payments() {
  return (
    <RequireRole
      roles={PAYMENT_ROLES}
      title="Payments"
      heading="Only supervisors and superadmins can view payments"
      body="Ask a supervisor if you need the details of a payment."
      fallback={
        <TablePageSkeleton
          title="Payments"
          loadingLabel="Loading payments…"
          filterLayout="dates-chips"
          columnCount={COLUMN_COUNT}
          skeletonRow={(i) => <PaymentSkeletonRow index={i} />}
          head={
            <>
              <DataTableHead className={COL.paidAt}>Paid</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.order}`}>Order</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.method}`}>Method</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.status}`}>Status</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.receivedBy}`}>Received by</DataTableHead>
              <DataTableHead className={`w-px text-right ${COL.amount}`}>Amount</DataTableHead>
              <DataTableHead className={`w-px ${COL.view}`}>
                <span className="sr-only">Actions</span>
              </DataTableHead>
            </>
          }
        />
      }
    >
      <PaymentsPage />
    </RequireRole>
  );
}
