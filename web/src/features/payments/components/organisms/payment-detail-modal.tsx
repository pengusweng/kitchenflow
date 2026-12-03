"use client";

import { CircleAlert, RotateCcw, X } from "lucide-react";
import type { ReactNode } from "react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogClose, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import DetailRow from "@/src/components/ui/molecules/detail-row";
import OrderStatusBadge from "@/src/features/orders/components/atoms/order-status-badge";
import PaymentStatus from "@/src/features/orders/components/atoms/payment-status";
import OrderItems from "@/src/features/orders/components/molecules/order-items";
import { CHANNEL_LABEL, formatPeso } from "@/src/features/orders/utils/orders";
import {
  DISCOUNT_LABEL,
  formatMoment,
  KIND_LABEL,
  recordedDelay,
  type PaidOrder,
  type Payment,
} from "../../utils/payments";

type PaymentDetailModalProps = {
  /** The table row, shown straight away. */
  payment: Payment | null;
  /** The order it settled, once loaded. */
  order: PaidOrder | null;
  /** Why the order couldn't load, if it couldn't. */
  error?: string | null;
  onRetry?: () => void;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onOpenChangeComplete?: (open: boolean) => void;
  /** True while a deep-linked payment is still being fetched. */
  loading?: boolean;
  /** Error message if a deep-linked payment could not be loaded. */
  loadError?: string;
};

// DESIGN.md › Elevation: dialogs get Shadow 3. Shadows vanish on the dark
// surface, so dark mode swaps it for a hairline edge instead of stacking both.
const SURFACE =
  "shadow-[0_8px_24px_rgba(25,41,62,0.14),0_2px_8px_rgba(25,41,62,0.08)] dark:shadow-none dark:ring-1 dark:ring-hairline";

// Identifiers: selectable in one click, wrapped anywhere.
function Code({ children }: { children: string }) {
  return <span className="font-mono text-[0.8125rem] break-all text-ink-muted select-all">{children}</span>;
}

function Line({ label, children, detail }: { label: ReactNode; children: ReactNode; detail?: ReactNode }) {
  return (
    <div className="flex items-baseline justify-between gap-4 pt-2">
      <dt className="text-ink-muted">
        {label}
        {detail ? <span className="block text-[0.8125rem]">{detail}</span> : null}
      </dt>
      <dd className="shrink-0 text-ink">{children}</dd>
    </div>
  );
}

// Subtotal, then what came off it, then what was paid: the three always add up.
function Charges({ order, payment }: { order: PaidOrder; payment: Payment }) {
  const { discount } = order;
  return (
    <section aria-label="Charges" className="text-sm">
      <dl>
        {discount ? (
          <>
            <Line label="Less VAT (12%)">−{formatPeso(discount.vatExempt)}</Line>
            <Line
              label={`${DISCOUNT_LABEL[discount.type]} discount (20%)`}
              detail={
                <>
                  {discount.holderName} · <Code>{discount.idNumber}</Code>
                </>
              }
            >
              −{formatPeso(discount.amount)}
            </Line>
          </>
        ) : null}
        <div className="mt-3 flex items-baseline justify-between gap-4 border-t border-hairline pt-3 font-semibold text-ink">
          <dt>Total paid</dt>
          <dd className="text-base">{formatPeso(payment.amount)}</dd>
        </div>
      </dl>
      {/* Payments record the order total at the time; flag it if the order changed since. */}
      {Math.abs(order.total - payment.amount) >= 0.005 ? (
        <p role="note" className="mt-2 text-[0.8125rem] leading-5 text-danger-ink dark:text-destructive">
          The order now totals {formatPeso(order.total)}, which no longer matches this payment.
        </p>
      ) : null}
    </section>
  );
}

function OrderSkeleton() {
  return (
    <div aria-hidden="true" className="motion-safe:animate-pulse">
      <p className="mt-6 mb-1 text-sm font-semibold text-ink">Order</p>
      {["w-32", "w-40"].map((width) => (
        <div
          key={width}
          className="grid grid-cols-[7.5rem_minmax(0,1fr)] gap-x-4 border-t border-hairline py-3 sm:grid-cols-[9rem_minmax(0,1fr)]"
        >
          <SkeletonBar className="w-16" />
          <SkeletonBar className={width} />
        </div>
      ))}
      <p className="mt-6 mb-1 text-sm font-semibold text-ink">Items</p>
      {["w-40", "w-32"].map((width) => (
        <div key={width} className="grid grid-cols-[2rem_minmax(0,1fr)_auto] gap-x-3 border-t border-hairline py-3">
          <SkeletonBar className="w-5" />
          <SkeletonBar className={width} />
          <SkeletonBar className="w-16" />
        </div>
      ))}
    </div>
  );
}

export default function PaymentDetailModal({
  payment,
  order,
  error = null,
  onRetry,
  open,
  onOpenChange,
  onOpenChangeComplete,
  loading = false,
  loadError,
}: PaymentDetailModalProps) {
  const paid = payment ? formatMoment(payment.paidAt) : null;
  const refunded = payment?.refundedAt ? formatMoment(payment.refundedAt) : null;
  const delay = payment ? recordedDelay(payment.paidAt, payment.recordedAt) : null;
  const placed = order ? formatMoment(order.placedAt) : null;

  return (
    <Dialog open={open} onOpenChange={onOpenChange} onOpenChangeComplete={onOpenChangeComplete}>
      <DialogContent
        showCloseButton={false}
        className={`flex max-h-[calc(100dvh-2rem)] flex-col gap-0 overflow-hidden rounded-xl bg-card p-0 text-ink ring-0 sm:max-w-xl ${SURFACE}`}
      >
        <DialogHeader className="flex-row items-center justify-between gap-4 border-b border-hairline py-3 pr-3 pl-6">
          <div className="flex min-w-0 flex-wrap items-center gap-x-3 gap-y-1">
            <DialogTitle className="text-lg font-semibold text-ink">
              {payment ? (
                <>
                  <span className="sr-only">Payment of </span>
                  {formatPeso(payment.amount)}
                  <span className="font-normal text-ink-muted">
                    <span className="sr-only"> for</span> · {payment.orderCode}
                  </span>
                </>
              ) : loading ? (
                "Loading payment…"
              ) : (
                "Payment"
              )}
            </DialogTitle>
            {order ? <OrderStatusBadge status={order.status} /> : null}
          </div>
          <DialogClose
            render={<Button variant="ghost" size="icon-lg" className="size-10 text-ink-muted hover:text-ink" />}
          >
            <X aria-hidden="true" className="size-5" />
            <span className="sr-only">Close</span>
          </DialogClose>
        </DialogHeader>

        {payment ? (
          <div className="overflow-y-auto px-6 pt-2 pb-5" aria-busy={!order && !error}>
            {/* The header already draws a rule above the first row. */}
            <dl className="[&>div:first-child]:border-t-0">
              <DetailRow label="Status">
                <PaymentStatus payment={payment.status} />
              </DetailRow>
              <DetailRow label="Method">
                <span className="flex flex-col gap-0.5">
                  {KIND_LABEL[payment.kind]}
                  {payment.reference ? <Code>{payment.reference}</Code> : null}
                </span>
              </DetailRow>
              {payment.kind === "CASH" ? (
                <DetailRow label="Cash tendered">
                  {formatPeso(payment.tendered)}
                  <span className="text-ink-muted"> · {formatPeso(payment.change)} change</span>
                </DetailRow>
              ) : null}
              <DetailRow label="Received by">{payment.receivedBy}</DetailRow>
              <DetailRow label="Paid">
                <span className="flex flex-col gap-0.5">
                  <time dateTime={payment.paidAt}>
                    {paid?.date}, <span className="whitespace-nowrap">{paid?.time}</span>
                  </time>
                  {/* Only worth a line when the entry lagged the payment. */}
                  {delay ? <span className="text-ink-muted">Entered {delay} later</span> : null}
                </span>
              </DetailRow>
              {payment.refundedAt && refunded ? (
                <DetailRow label="Refunded">
                  <span className="flex flex-col gap-0.5">
                    <span>
                      <time dateTime={payment.refundedAt}>
                        {refunded.date}, <span className="whitespace-nowrap">{refunded.time}</span>
                      </time>
                      {payment.refundedBy ? <span className="text-ink-muted"> · by {payment.refundedBy}</span> : null}
                    </span>
                    {payment.refundReason ? <span className="text-ink-muted">{payment.refundReason}</span> : null}
                  </span>
                </DetailRow>
              ) : null}
            </dl>

            {order ? (
              <>
                <section aria-labelledby="paid-order-heading">
                  <h3 id="paid-order-heading" className="mt-6 mb-1 text-sm font-semibold text-ink">
                    Order
                  </h3>
                  <dl>
                    <DetailRow label="Channel">
                      <span className="flex flex-col gap-0.5">
                        <span>
                          {CHANNEL_LABEL[order.channel]}
                          {order.table ? <span className="text-ink-muted"> · Table {order.table}</span> : null}
                        </span>
                        {order.externalReference && order.externalReference !== payment.reference ? (
                          <Code>{order.externalReference}</Code>
                        ) : null}
                      </span>
                    </DetailRow>
                    <DetailRow label="Placed">
                      <time dateTime={order.placedAt}>
                        {placed?.date}, <span className="whitespace-nowrap">{placed?.time}</span>
                      </time>
                    </DetailRow>
                    {order.notes ? <DetailRow label="Order note">{order.notes}</DetailRow> : null}
                  </dl>
                </section>

                <OrderItems order={order} totalLabel={order.discount ? "Subtotal" : "Total"} />
                {order.discount || Math.abs(order.total - payment.amount) >= 0.005 ? (
                  <Charges order={order} payment={payment} />
                ) : null}
              </>
            ) : error ? (
              <div
                role="alert"
                className="mt-6 flex items-start gap-2.5 rounded-lg bg-destructive/8 px-3 py-2.5 text-sm leading-5 text-danger-ink dark:text-destructive"
              >
                <CircleAlert aria-hidden="true" className="mt-px size-4 shrink-0 text-destructive" />
                <p className="flex-1">{error}</p>
                {onRetry ? (
                  <button
                    type="button"
                    onClick={onRetry}
                    className="-my-1 inline-flex h-7 shrink-0 cursor-pointer items-center gap-1.5 rounded-md px-2 font-semibold text-ink outline-none hover:bg-ink/6 focus-visible:ring-2 focus-visible:ring-primary"
                  >
                    <RotateCcw aria-hidden="true" className="size-3.5" />
                    Try again
                  </button>
                ) : null}
              </div>
            ) : (
              <>
                <p className="sr-only" role="status">
                  Loading the order…
                </p>
                <OrderSkeleton />
              </>
            )}

            <p className="mt-6 text-[0.8125rem] text-ink-muted">
              Payment ID <Code>{payment.id}</Code>
            </p>
          </div>
        ) : (
          <div className="px-6 py-6 text-sm">
            {loading ? (
              <p className="text-ink-muted" role="status">
                Loading payment…
              </p>
            ) : (
              <p className={loadError ? "text-danger-ink" : "text-ink-muted"} role={loadError ? "alert" : undefined}>
                {loadError ?? "Payment not found."}
              </p>
            )}
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
}
