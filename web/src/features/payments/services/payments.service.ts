import {
  paidOrderSchema,
  paymentSchema,
  paymentsPageSchema,
  type PaidOrderRecord,
  type PaymentRecord,
  type PaymentsPage,
} from "../schemas/paymentSchema";

export type PaymentSortField = "paid_at" | "amount" | "payment_method";

/**
 * How the money came in, as a supervisor reconciles it. Platform-settled
 * payments split by platform, because GrabFood and foodpanda pay out separately.
 */
export type PaymentKind = "CASH" | "CARD" | "E_WALLET" | "GRABFOOD" | "FOODPANDA";
export type PaymentFilterStatus = "PAID" | "REFUNDED";

export type PaymentListFilters = {
  /** Order code, reference number, or the receiver's name or username. */
  search?: string;
  kind?: PaymentKind;
  status?: PaymentFilterStatus;
  /** Manila paid dates (YYYY-MM-DD), inclusive. */
  from?: string;
  to?: string;
  sort?: { by: PaymentSortField; order: "asc" | "desc" } | null;
};

export type GetPaymentsParams = PaymentListFilters & { page: number; limit: number };

async function getJson(path: string): Promise<{ status: number; body: unknown }> {
  let response: Response;
  try {
    response = await fetch(path, {
      headers: { Accept: "application/json" },
      cache: "no-store",
      signal: AbortSignal.timeout(10_000),
    });
  } catch {
    throw new Error("Unable to reach the server. Check the connection and try again.");
  }
  if (response.status === 401) throw new Error("Your session has expired. Please sign in again.");
  const body: unknown = response.ok ? await response.json().catch(() => null) : null;
  return { status: response.status, body };
}

function setKind(params: URLSearchParams, kind: PaymentKind) {
  if (kind === "GRABFOOD" || kind === "FOODPANDA") {
    params.set("payment_method", "PLATFORM_SETTLED");
    params.set("order_channel", kind);
  } else {
    params.set("payment_method", kind);
  }
}

export async function getPayments({
  page,
  limit,
  search,
  kind,
  status,
  from,
  to,
  sort,
}: GetPaymentsParams): Promise<PaymentsPage> {
  const params = new URLSearchParams({ page: String(page), limit: String(limit) });
  if (search) params.set("search", search);
  if (kind) setKind(params, kind);
  if (status) params.set("status", status);
  if (from) params.set("from", from);
  if (to) params.set("to", to);
  if (sort) {
    params.set("sortBy", sort.by);
    params.set("sortOrder", sort.order);
  }

  const { status: code, body } = await getJson(`/api/payments?${params}`);
  if (code === 403) throw new Error("You don't have permission to view payments.");
  if (code === 400) throw new Error("Check the date range: the start date must be on or before the end date.");
  if (code < 200 || code >= 300) throw new Error("Payments didn't load. The server may be busy.");

  const result = paymentsPageSchema.safeParse(body);
  if (!result.success) throw new Error("The server returned an invalid payment list.");
  return result.data;
}

/** One payment by ID, for deep-linking ?payment=<uuid>. */
export async function getPayment(paymentId: string): Promise<PaymentRecord> {
  const { status: code, body } = await getJson(`/api/payments/${encodeURIComponent(paymentId)}`);
  if (code === 403) throw new Error("You don't have permission to view this payment.");
  if (code === 404) throw new Error("Payment not found.");
  if (code < 200 || code >= 300) throw new Error("The payment didn't load. The server may be busy.");

  const result = paymentSchema.safeParse(body);
  if (!result.success) throw new Error("The server returned an invalid payment.");
  return result.data;
}

/** The order a payment settled, with its lines, totals and discount. */
export async function getPaidOrder(orderId: string): Promise<PaidOrderRecord> {
  const { status: code, body } = await getJson(`/api/orders/${encodeURIComponent(orderId)}`);
  if (code === 403) throw new Error("You don't have permission to view this order.");
  if (code === 404) throw new Error("The order for this payment no longer exists.");
  if (code < 200 || code >= 300) throw new Error("The order didn't load. The server may be busy.");

  const result = paidOrderSchema.safeParse(body);
  if (!result.success) throw new Error("The server returned an invalid order.");
  return result.data;
}
