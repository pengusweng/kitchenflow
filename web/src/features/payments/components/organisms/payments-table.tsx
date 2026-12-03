import type { ReactNode } from "react";
import SortableHead from "@/src/components/ui/molecules/sortable-head";
import { DataTable, DataTableHead } from "@/src/components/ui/organisms/data-table";
import { formatPaidAt, type Payment, type PaymentSort, type PaymentSortField } from "../../utils/payments";
import { COL, COLUMN_COUNT } from "../../utils/table-columns";
import PaymentRow from "../molecules/payment-row";
import PaymentSkeletonRow from "../molecules/payment-skeleton-row";

type PaymentsTableProps = {
  payments: Payment[];
  /** One day's payments show only the time; the date would repeat on every row. */
  singleDay: boolean;
  today: string | undefined;
  sort: PaymentSort;
  onSort: (field: PaymentSortField) => void;
  onView?: (payment: Payment) => void;
  loading?: boolean;
  refreshing?: boolean;
  skeletonRows?: number;
  emptyMessage?: ReactNode;
  footer?: ReactNode;
};

export default function PaymentsTable({
  payments,
  singleDay,
  today,
  sort,
  onSort,
  onView,
  loading = false,
  refreshing = false,
  skeletonRows,
  emptyMessage = "No payments yet.",
  footer,
}: PaymentsTableProps) {
  return (
    <DataTable
      label="Payments"
      columnCount={COLUMN_COUNT}
      loading={loading}
      refreshing={refreshing}
      loadingLabel="Loading payments…"
      skeletonRows={skeletonRows}
      skeletonRow={(i) => <PaymentSkeletonRow index={i} />}
      emptyMessage={emptyMessage}
      footer={footer}
      head={
        <>
          <SortableHead field="paid_at" label="Paid" sort={sort} onSort={onSort} className={COL.paidAt} />
          <DataTableHead className={`hidden md:table-cell ${COL.order}`}>Order</DataTableHead>
          <SortableHead
            field="payment_method"
            label="Method"
            sort={sort}
            onSort={onSort}
            className={`hidden md:table-cell ${COL.method}`}
          />
          <DataTableHead className={`hidden md:table-cell ${COL.status}`}>Status</DataTableHead>
          <DataTableHead className={`hidden md:table-cell ${COL.receivedBy}`}>Received by</DataTableHead>
          {/* The sort icon leads here, so the label's last digit lines up with the amounts below. */}
          <SortableHead
            field="amount"
            label="Amount"
            sort={sort}
            onSort={onSort}
            className={`w-px text-right [&_button]:-mr-2 [&_button]:ml-0 [&_button]:flex-row-reverse ${COL.amount}`}
          />
          <DataTableHead className={`w-px ${COL.view}`}>
            <span className="sr-only">Actions</span>
          </DataTableHead>
        </>
      }
      rows={payments.map((payment) => (
        <PaymentRow
          key={payment.id}
          payment={payment}
          paid={formatPaidAt(payment.paidAt, singleDay, today)}
          onView={onView}
        />
      ))}
    />
  );
}
