import { TableCell, TableRow } from "@/components/ui/table";
import ViewButton from "@/src/components/ui/atoms/view-button";
import PaymentStatus from "@/src/features/orders/components/atoms/payment-status";
import { formatPeso } from "@/src/features/orders/utils/orders";
import { KIND_LABEL, type Payment } from "../../utils/payments";
import PaymentMethod from "../atoms/payment-method";

type PaymentRowProps = {
  payment: Payment;
  /** The day and time to show, already shortened for the list's date range. */
  paid: { day: string | null; time: string };
  onView?: (payment: Payment) => void;
};

export default function PaymentRow({ payment, paid, onView }: PaymentRowProps) {
  const amount = formatPeso(payment.amount);
  const refunded = payment.status === "REFUNDED";
  return (
    <TableRow className="border-hairline hover:bg-surface-hover/50">
      <TableCell className="px-3 py-3 md:px-4">
        <div className="flex flex-col gap-0.5">
          <time dateTime={payment.paidAt} className="whitespace-nowrap text-ink">
            {paid.day ? <span className="text-ink-muted">{paid.day}, </span> : null}
            {paid.time}
          </time>
          {/* Narrow screens drop the Order, Method and Status columns; they ride along here instead. */}
          <span className="whitespace-nowrap text-ink-muted md:hidden">
            {payment.orderCode} · {KIND_LABEL[payment.kind]}
            {refunded ? " · Refunded" : ""}
          </span>
        </div>
      </TableCell>
      <TableCell className="hidden px-4 py-3 font-semibold text-ink tabular-nums slashed-zero md:table-cell">
        {payment.orderCode}
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <div className="flex flex-col gap-0.5">
          <PaymentMethod kind={payment.kind} />
          {payment.reference ? (
            <span className="font-mono text-[0.8125rem] break-all text-ink-muted select-all">{payment.reference}</span>
          ) : null}
        </div>
      </TableCell>
      <TableCell className="hidden px-4 py-3 md:table-cell">
        <PaymentStatus payment={payment.status} />
      </TableCell>
      <TableCell className="hidden px-4 py-3 text-ink md:table-cell xl:whitespace-normal">{payment.receivedBy}</TableCell>
      <TableCell
        className={`px-3 py-3 text-right font-semibold tabular-nums md:px-4 ${
          refunded ? "text-ink-muted line-through" : "text-ink"
        }`}
      >
        {amount}
      </TableCell>
      <TableCell className="py-3 pr-1.5 pl-1 text-right md:pr-2 md:pl-4">
        <ViewButton
          label={`View ${refunded ? "refunded " : ""}${amount} payment for ${payment.orderCode}, taken by ${payment.receivedBy}`}
          onClick={() => onView?.(payment)}
        />
      </TableCell>
    </TableRow>
  );
}
