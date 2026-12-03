import type { OrderChannel, PaymentMethod } from "@/src/features/orders/schemas/orderSchema";
import { toOrderDetail, toOrderSummary, type OrderDetail } from "@/src/features/orders/utils/orders";
import type { DiscountType, PaidOrderRecord, PaymentRecord, PaymentsPage } from "../schemas/paymentSchema";
import type { PaymentFilterStatus, PaymentKind, PaymentSortField } from "../services/payments.service";

export type { PaymentFilterStatus, PaymentKind, PaymentMethod, PaymentSortField };

export const PAYMENTS_PAGE_SIZE = 15;

export type PaymentSort = { by: PaymentSortField; order: "asc" | "desc" } | null;

export const PAYMENT_KINDS: PaymentKind[] = ["CASH", "CARD", "E_WALLET", "GRABFOOD", "FOODPANDA"];
export const PAYMENT_FILTER_STATUSES: PaymentFilterStatus[] = ["PAID", "REFUNDED"];

export const PAYMENT_STATUS_LABEL: Record<PaymentFilterStatus, string> = {
  PAID: "Paid",
  REFUNDED: "Refunded",
};

/** One word per kind, used in the filter, the table and the summary alike. */
export const KIND_LABEL: Record<PaymentKind, string> = {
  CASH: "Cash",
  CARD: "Card",
  E_WALLET: "E-wallet",
  GRABFOOD: "GrabFood",
  FOODPANDA: "foodpanda",
};

/** Platform-settled payments are named after the platform that settled them. */
export function kindOf(method: PaymentMethod, channel: OrderChannel): PaymentKind {
  if (method !== "PLATFORM_SETTLED") return method;
  return channel === "FOODPANDA" ? "FOODPANDA" : "GRABFOOD";
}

/** A row of the payments table; carries every payment column so the modal can show it before the order loads. */
export type Payment = {
  id: string;
  orderId: string;
  /** The receipt's code, e.g. "ORD-00042". */
  orderCode: string;
  kind: PaymentKind;
  /** Card, e-wallet or platform reference; cash has none. */
  reference: string | null;
  /** The order total that was paid. */
  amount: number;
  /** What the customer handed over. */
  tendered: number;
  /** Cash handed back: tendered minus amount, never below zero. */
  change: number;
  receivedBy: string;
  status: PaymentFilterStatus;
  refundedAt: string | null;
  refundReason: string | null;
  refundedBy: string | null;
  /** ISO timestamps. */
  paidAt: string;
  recordedAt: string;
};

export function toPayment(row: PaymentRecord): Payment {
  const refundedAt = row.refunded_at ?? null;
  return {
    id: row.payment_id,
    orderId: row.order_id,
    orderCode: row.order_code,
    kind: kindOf(row.payment_method, row.order_channel),
    reference: row.payment_reference,
    amount: row.amount,
    tendered: row.amount_tendered,
    // Rounded to centavos so 300 - 249.9 reads 50.10, not 50.099999.
    change: Math.max(0, Math.round((row.amount_tendered - row.amount) * 100) / 100),
    receivedBy: row.received_by_name,
    status: refundedAt ? "REFUNDED" : "PAID",
    refundedAt,
    refundReason: row.refund_reason ?? null,
    refundedBy: row.refunded_by_name ?? null,
    paidAt: row.paid_at,
    recordedAt: row.created_at,
  };
}

const METHOD_ORDER: Record<PaymentMethod, number> = { CASH: 0, CARD: 1, E_WALLET: 2, PLATFORM_SETTLED: 3 };

export type PaymentsSummary = {
  amount: number;
  /** Number of non-refunded payments included in the total. */
  paidCount: number;
  parts: { key: string; label: string; amount: number; count: number }[];
};

/**
 * The money behind the current filter (excluding refunded payments). Platform
 * payouts are one method on the server, so they are labelled by the platform
 * filter when one is chosen.
 */
export function toSummary(summary: PaymentsPage["meta"]["summary"], kind: PaymentKind | undefined): PaymentsSummary {
  const platformLabel = kind === "GRABFOOD" || kind === "FOODPANDA" ? KIND_LABEL[kind] : "GrabFood & foodpanda";
  const parts = [...summary.by_method]
    .sort((a, b) => METHOD_ORDER[a.payment_method] - METHOD_ORDER[b.payment_method])
    .map((group) => ({
      key: group.payment_method,
      label: group.payment_method === "PLATFORM_SETTLED" ? platformLabel : KIND_LABEL[group.payment_method],
      amount: group.amount,
      count: group.count,
    }));
  return {
    amount: summary.amount,
    paidCount: parts.reduce((sum, part) => sum + part.count, 0),
    // Counter money first, the way a drawer is counted.
    parts,
  };
}

export type OrderDiscount = {
  type: DiscountType;
  idNumber: string;
  holderName: string;
  vatExempt: number;
  amount: number;
};

/** The order a payment settled: its lines and ticket, plus what was charged. */
export type PaidOrder = OrderDetail & {
  subtotal: number;
  total: number;
  discount: OrderDiscount | null;
};

export function toPaidOrder(record: PaidOrderRecord): PaidOrder {
  const discount = record.discount_order ?? null;
  return {
    ...toOrderDetail(toOrderSummary(record), record),
    subtotal: record.subtotal,
    total: record.total,
    discount: discount
      ? {
          type: discount.discount_type,
          idNumber: discount.id_number,
          holderName: discount.holder_name,
          vatExempt: discount.vat_exempt_amount,
          amount: discount.discount_amount,
        }
      : null,
  };
}

export const DISCOUNT_LABEL: Record<DiscountType, string> = {
  SENIOR_CITIZEN: "Senior citizen",
  PWD: "PWD",
};

// Pinned to Manila so server and client render the same string (no hydration mismatch).
const TIME = new Intl.DateTimeFormat("en-PH", { timeZone: "Asia/Manila", hour: "numeric", minute: "2-digit" });
const DAY = new Intl.DateTimeFormat("en-PH", { timeZone: "Asia/Manila", month: "short", day: "numeric" });
const DAY_YEAR = new Intl.DateTimeFormat("en-PH", {
  timeZone: "Asia/Manila",
  month: "short",
  day: "numeric",
  year: "numeric",
});
const FULL_DAY = new Intl.DateTimeFormat("en-PH", {
  timeZone: "Asia/Manila",
  weekday: "short",
  month: "short",
  day: "numeric",
  year: "numeric",
});
const YEAR = new Intl.DateTimeFormat("en-PH", { timeZone: "Asia/Manila", year: "numeric" });

/**
 * For the table. A single-day list shows only the time; otherwise the day
 * leads, with the year only when it isn't this year's.
 */
export function formatPaidAt(iso: string, singleDay: boolean, today: string | undefined) {
  const date = new Date(iso);
  const time = TIME.format(date);
  if (singleDay) return { day: null, time };
  const sameYear = today !== undefined && YEAR.format(date) === today.slice(0, 4);
  return { day: (sameYear ? DAY : DAY_YEAR).format(date), time };
}

/** For the detail modal: "Mon, Nov 30, 2026" and "10:13 AM". Minutes are enough for money. */
export function formatMoment(iso: string) {
  const date = new Date(iso);
  return { date: FULL_DAY.format(date), time: TIME.format(date) };
}

/** "14 min", "2 h 5 min": how long after the payment it was entered. Null under a minute. */
export function recordedDelay(paidAt: string, recordedAt: string): string | null {
  const minutes = Math.floor((Date.parse(recordedAt) - Date.parse(paidAt)) / 60_000);
  if (!Number.isFinite(minutes) || minutes < 1) return null;
  if (minutes < 60) return `${minutes} min`;
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return rest ? `${hours} h ${rest} min` : `${hours} h`;
}
