import { expect, test } from "vitest";
import type { PaymentRecord } from "../schemas/paymentSchema";
import { formatPaidAt, kindOf, recordedDelay, toPayment, toSummary } from "./payments";

const ROW: PaymentRecord = {
  payment_id: "00000000-0000-4000-8000-000000000020",
  order_id: "00000000-0000-4000-8000-000000000010",
  received_by_id: "00000000-0000-4000-8000-000000000030",
  received_by_name: "Juan Dela Cruz",
  order_code: "ORD-00042",
  order_channel: "DINE_IN",
  payment_method: "CASH",
  payment_reference: null,
  amount: 249.9,
  amount_tendered: 300,
  paid_at: "2026-11-27T04:15:00.000Z",
  created_at: "2026-11-27T04:15:00.000Z",
};

test("works out the change to the centavo", () => {
  expect(toPayment(ROW).change).toBe(50.1);
});

test("has no change when the exact amount was tendered", () => {
  expect(toPayment({ ...ROW, payment_method: "CARD", amount_tendered: 249.9, payment_reference: "4111" })).toMatchObject({
    change: 0,
    kind: "CARD",
    reference: "4111",
    orderCode: "ORD-00042",
  });
});

test.each([
  ["PLATFORM_SETTLED", "GRABFOOD", "GRABFOOD"],
  ["PLATFORM_SETTLED", "FOODPANDA", "FOODPANDA"],
  ["E_WALLET", "TAKEAWAY", "E_WALLET"],
] as const)("names a %s payment on %s as %s", (method, channel, kind) => {
  expect(kindOf(method, channel)).toBe(kind);
});

test("marks refunded payments and carries refund metadata", () => {
  expect(toPayment(ROW)).toMatchObject({ status: "PAID", refundedAt: null, refundReason: null, refundedBy: null });
  expect(
    toPayment({
      ...ROW,
      refunded_at: "2026-11-27T05:00:00.000Z",
      refund_reason: "Wrong order served.",
      refunded_by_name: "Maria Clara",
    }),
  ).toMatchObject({
    status: "REFUNDED",
    refundedAt: "2026-11-27T05:00:00.000Z",
    refundReason: "Wrong order served.",
    refundedBy: "Maria Clara",
  });
});

test("labels platform totals by the chosen platform, or both when none is chosen", () => {
  const summary = { amount: 300, by_method: [{ payment_method: "PLATFORM_SETTLED" as const, count: 2, amount: 300 }] };

  expect(toSummary(summary, "FOODPANDA")).toMatchObject({ paidCount: 2, amount: 300 });
  expect(toSummary(summary, "FOODPANDA").parts[0].label).toBe("foodpanda");
  expect(toSummary(summary, undefined).parts[0].label).toBe("GrabFood & foodpanda");
});

test("shows only the time on a single-day list, and drops this year's year otherwise", () => {
  expect(formatPaidAt("2026-11-27T04:15:00.000Z", true, "2026-11-27")).toEqual({ day: null, time: "12:15 PM" });
  expect(formatPaidAt("2026-11-27T04:15:00.000Z", false, "2026-11-30").day).toBe("Nov 27");
  expect(formatPaidAt("2025-11-27T04:15:00.000Z", false, "2026-11-30").day).toBe("Nov 27, 2025");
});

test.each([
  ["2026-11-27T04:15:30.000Z", null],
  ["2026-11-27T04:29:00.000Z", "14 min"],
  ["2026-11-27T06:20:00.000Z", "2 h 5 min"],
  ["2026-11-27T06:15:00.000Z", "2 h"],
])("describes an entry made at %s as %s after the payment", (recordedAt, expected) => {
  expect(recordedDelay("2026-11-27T04:15:00.000Z", recordedAt)).toBe(expected);
});
