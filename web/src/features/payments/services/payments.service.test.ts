import { afterEach, describe, expect, test, vi } from "vitest";
import { getPaidOrder, getPayments } from "./payments.service";

const ORDER_ID = "00000000-0000-4000-8000-000000000010";
const SUMMARY = { amount: "250.00", by_method: [{ payment_method: "CASH", count: 1, amount: "250.00" }] };
const EMPTY_SUMMARY = { amount: "0", by_method: [] };

const PAYMENT = {
  payment_id: "00000000-0000-4000-8000-000000000020",
  order_id: ORDER_ID,
  received_by_id: "00000000-0000-4000-8000-000000000030",
  received_by_name: "Juan Dela Cruz",
  order_code: "ORD-00042",
  order_channel: "DINE_IN",
  payment_method: "CASH",
  payment_reference: null,
  amount: "250.00",
  amount_tendered: "300.00",
  paid_at: "2026-11-27T04:15:00.000Z",
  created_at: "2026-11-27T04:15:00.000Z",
};

function respondWith(status: number, body: unknown = null) {
  const fetch = vi.fn().mockResolvedValue(new Response(JSON.stringify(body), { status }));
  vi.stubGlobal("fetch", fetch);
  return fetch;
}

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("getPayments", () => {
  test("sends the filters and sort, and parses amounts as numbers", async () => {
    const fetch = respondWith(200, {
      data: [PAYMENT],
      meta: { page: 2, limit: 15, total: 16, totalPages: 2, summary: SUMMARY },
    });

    const page = await getPayments({
      page: 2,
      limit: 15,
      search: "juan",
      kind: "CASH",
      status: "REFUNDED",
      from: "2026-11-01",
      to: "2026-11-27",
      sort: { by: "amount", order: "desc" },
    });

    expect(page.data[0]).toMatchObject({ amount: 250, amount_tendered: 300, order_code: "ORD-00042" });
    expect(page.meta.summary).toEqual({ amount: 250, by_method: [{ payment_method: "CASH", count: 1, amount: 250 }] });
    const url = new URL(fetch.mock.calls[0][0] as string, "http://localhost");
    expect(url.pathname).toBe("/api/payments");
    expect(Object.fromEntries(url.searchParams)).toEqual({
      page: "2",
      limit: "15",
      search: "juan",
      payment_method: "CASH",
      status: "REFUNDED",
      from: "2026-11-01",
      to: "2026-11-27",
      sortBy: "amount",
      sortOrder: "desc",
    });
  });

  test("leaves unset filters out of the query", async () => {
    const fetch = respondWith(200, { data: [], meta: { page: 1, limit: 15, total: 0, totalPages: 0, summary: EMPTY_SUMMARY } });

    await getPayments({ page: 1, limit: 15 });

    expect(fetch).toHaveBeenCalledWith("/api/payments?page=1&limit=15", expect.any(Object));
  });

  test.each([
    ["GRABFOOD", { payment_method: "PLATFORM_SETTLED", order_channel: "GRABFOOD" }],
    ["FOODPANDA", { payment_method: "PLATFORM_SETTLED", order_channel: "FOODPANDA" }],
    ["E_WALLET", { payment_method: "E_WALLET" }],
  ] as const)("asks for %s payments by method and platform", async (kind, expected) => {
    const fetch = respondWith(200, { data: [], meta: { page: 1, limit: 15, total: 0, totalPages: 0, summary: EMPTY_SUMMARY } });

    await getPayments({ page: 1, limit: 15, kind });

    const url = new URL(fetch.mock.calls[0][0] as string, "http://localhost");
    url.searchParams.delete("page");
    url.searchParams.delete("limit");
    expect(Object.fromEntries(url.searchParams)).toEqual(expected);
  });

  test.each([
    [403, "You don't have permission to view payments."],
    [401, "Your session has expired. Please sign in again."],
    [500, "Payments didn't load. The server may be busy."],
  ])("fails with a readable message on %i", async (status, message) => {
    respondWith(status);

    await expect(getPayments({ page: 1, limit: 15 })).rejects.toThrow(message);
  });

  test("fails on a payment method the schema does not recognise", async () => {
    respondWith(200, {
      data: [{ ...PAYMENT, payment_method: "BARTER" }],
      meta: { page: 1, limit: 15, total: 1, totalPages: 1, summary: SUMMARY },
    });

    await expect(getPayments({ page: 1, limit: 15 })).rejects.toThrow("The server returned an invalid payment list.");
  });
});

describe("getPaidOrder", () => {
  const ORDER = {
    order_id: ORDER_ID,
    order_code: "ORD-00001",
    order_date: "2026-11-27T00:00:00.000Z",
    order_channel: "DINE_IN",
    status: "COMPLETED",
    payment_status: "PAID",
    table_reference: "4",
    external_order_reference: null,
    notes: null,
    cancellation_reason: null,
    confirmed_at: "2026-11-27T04:10:00.000Z",
    completed_at: "2026-11-27T04:30:00.000Z",
    cancelled_at: null,
    voided_at: null,
    created_at: "2026-11-27T04:05:00.000Z",
    subtotal: "280.00",
    total: "250.00",
    order_items_order: [],
    kitchen_tickets_order: null,
    discount_order: {
      discount_type: "SENIOR_CITIZEN",
      id_number: "OSCA-123",
      holder_name: "Maria Santos",
      vat_exempt_amount: "30.00",
      discount_amount: "30.00",
      applied_at: "2026-11-27T04:12:00.000Z",
    },
  };

  test("reads the totals and the discount", async () => {
    const fetch = respondWith(200, ORDER);

    const order = await getPaidOrder(ORDER_ID);

    expect(order).toMatchObject({ subtotal: 280, total: 250, discount_order: { discount_amount: 30 } });
    expect(fetch).toHaveBeenCalledWith(`/api/orders/${ORDER_ID}`, expect.any(Object));
  });

  test("accepts an order without a discount", async () => {
    respondWith(200, { ...ORDER, discount_order: null });

    await expect(getPaidOrder(ORDER_ID)).resolves.toMatchObject({ discount_order: null });
  });

  test("says when the order is gone", async () => {
    respondWith(404);

    await expect(getPaidOrder(ORDER_ID)).rejects.toThrow("The order for this payment no longer exists.");
  });
});
