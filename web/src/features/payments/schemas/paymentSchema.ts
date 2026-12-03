import { z } from "zod";
import { orderChannelSchema, orderDetailSchema, paymentMethodSchema } from "@/src/features/orders/schemas/orderSchema";

// IDs are Postgres uuid columns; z.guid() accepts any UUID shape (seeded IDs aren't always v4).
const id = z.guid();
const timestamp = z.iso.datetime({ offset: true });
// Amounts are Postgres decimals, serialized as JSON strings such as "250.00".
const money = z.coerce.number().refine(Number.isFinite, "Invalid amount.");

/** One row of GET /api/payments, and the body of GET /api/payments/:id. */
export const paymentSchema = z.object({
  payment_id: id,
  order_id: id,
  received_by_id: id,
  /** "First Last" of the staff member who took the payment. */
  received_by_name: z.string(),
  /** The receipt's code, e.g. "ORD-00042". */
  order_code: z.string(),
  order_channel: orderChannelSchema,
  payment_method: paymentMethodSchema,
  payment_reference: z.string().nullable(),
  /** Always the order total at the time of payment. */
  amount: money,
  /** What the customer handed over; above the amount only for cash. */
  amount_tendered: money,
  paid_at: timestamp,
  created_at: timestamp,
  refunded_at: timestamp.nullable().optional(),
  refund_reason: z.string().nullable().optional(),
  refunded_by_name: z.string().nullable().optional(),
});

export const paymentsPageSchema = z.object({
  data: z.array(paymentSchema),
  meta: z.object({
    page: z.number().int(),
    limit: z.number().int(),
    total: z.number().int(),
    totalPages: z.number().int(),
    /** Every matching payment across all pages, overall and per method. */
    summary: z.object({
      amount: money,
      by_method: z.array(
        z.object({ payment_method: paymentMethodSchema, count: z.number().int(), amount: money }),
      ),
    }),
  }),
});

export const discountTypeSchema = z.enum(["SENIOR_CITIZEN", "PWD"]);

const orderDiscountSchema = z.object({
  discount_type: discountTypeSchema,
  /** OSCA or PWD ID number. */
  id_number: z.string(),
  holder_name: z.string(),
  vat_exempt_amount: money,
  discount_amount: money,
  applied_at: timestamp,
});

/** GET /api/orders/:orderId, read with the totals and discount the payment detail needs. */
export const paidOrderSchema = orderDetailSchema.extend({
  subtotal: money,
  total: money,
  discount_order: orderDiscountSchema.nullable().optional(),
});

export type PaymentRecord = z.infer<typeof paymentSchema>;
export type PaymentsPage = z.infer<typeof paymentsPageSchema>;
export type PaidOrderRecord = z.infer<typeof paidOrderSchema>;
export type DiscountType = z.infer<typeof discountTypeSchema>;
