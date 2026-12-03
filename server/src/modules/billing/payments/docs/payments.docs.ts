import { applyDecorators } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiParam,
  ApiResponse,
  ApiTags,
} from '@nestjs/swagger';

const paymentExample = {
  payment_id: '7d3c2b1a-0f9e-4d8c-b7a6-5e4d3c2b1a0f',
  order_id: '0f1e2d3c-4b5a-4968-8776-655443322110',
  received_by_id: '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d',
  received_by_name: 'Juan Dela Cruz',
  order_code: 'ORD-00042',
  order_channel: 'DINE_IN',
  payment_method: 'CASH',
  payment_reference: null,
  amount: '250.00',
  amount_tendered: '300.00',
  paid_at: '2026-11-27T04:15:00.000Z',
  created_at: '2026-11-27T04:15:00.000Z',
};

// Reads add the order's senior or PWD discount, or null when it has none.
const paymentReadExample = {
  ...paymentExample,
  amount: '178.57',
  amount_tendered: '200.00',
  discount: {
    discount_type: 'SENIOR_CITIZEN',
    holder_name: 'Juan Dela Cruz',
    vat_exempt_amount: '26.79',
    discount_amount: '44.64',
    applied_at: '2026-11-27T04:10:00.000Z',
  },
};

const DISCOUNT_NOTE =
  "Each payment carries its order's discount (type, holder name, VAT exemption, discount amount and applied_at), or discount: null when the order has none. The amount is already the discounted total.";

const idParam = (description: string) =>
  ApiParam({ name: 'id', format: 'uuid', description });

export function PaymentsDocs() {
  return applyDecorators(
    ApiTags('Payments'),
    ApiBearerAuth(),
    ApiResponse({ status: 400, description: 'Invalid UUID, query or body.' }),
    ApiResponse({
      status: 401,
      description: 'Missing, invalid or expired bearer session.',
    }),
    ApiResponse({ status: 403, description: 'Role access denied.' }),
  );
}

export function CreatePaymentDocs() {
  return applyDecorators(
    ApiOperation({
      summary:
        'Record the payment for an order (supervisors, cashier staff and superadmins).',
      description:
        'Send only the payment method, amount_tendered and, for card or e-wallet, payment_reference. The payment amount is always the order total. Cash must tender at least the total (400 INSUFFICIENT_AMOUNT_TENDERED); card and e-wallet must tender exactly the total (400 AMOUNT_TENDERED_MISMATCH). The receiving user is the session user.',
    }),
    ApiParam({ name: 'orderId', format: 'uuid', description: 'Order UUID.' }),
    ApiResponse({
      status: 201,
      description: 'The created payment.',
      content: { 'application/json': { example: paymentExample } },
    }),
    ApiResponse({ status: 404, description: 'Order not found.' }),
  );
}

export function RefundPaymentDocs() {
  return applyDecorators(
    ApiOperation({
      summary:
        "Record a full refund for an order's payment (supervisors and superadmins).",
      description:
        'Records a full refund on the order payment with a required refund_reason and marks the order payment_status as REFUNDED in one transaction. Returns 404 ORDER_NOT_FOUND or PAYMENT_NOT_FOUND if missing, and 409 ORDER_ALREADY_REFUNDED if already refunded.',
    }),
    ApiParam({ name: 'orderId', format: 'uuid', description: 'Order UUID.' }),
    ApiResponse({
      status: 200,
      description: 'The refunded payment.',
      content: {
        'application/json': {
          example: {
            ...paymentExample,
            refunded_by_id: '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d',
            refund_reason: 'Wrong order served.',
            refunded_at: '2026-11-30T15:00:00.000Z',
          },
        },
      },
    }),
    ApiResponse({
      status: 404,
      description: 'Order or payment not found.',
    }),
    ApiResponse({
      status: 409,
      description: 'Order payment is already refunded.',
    }),
  );
}

export function FindAllPaymentsDocs() {
  return applyDecorators(
    ApiOperation({
      summary: 'List payments (supervisors and superadmins).',
      description:
        'Supports page, limit, payment_method, order_channel, status (PAID or REFUNDED), received_by_id, from and to (Asia/Manila paid dates), search (reference, order code or receiver), sortBy and sortOrder. Without sortBy the most recent payments come first. meta.summary totals every matching non-refunded payment, across all pages, overall and by method (refunded payments are excluded from totals). ' +
        DISCOUNT_NOTE,
    }),
    ApiResponse({
      status: 200,
      description:
        'Paginated payments in data, with page, limit, total, totalPages and summary in meta.',
      content: {
        'application/json': {
          examples: {
            populated: {
              summary: 'One matching payment',
              value: {
                data: [paymentReadExample],
                meta: {
                  page: 1,
                  limit: 10,
                  total: 1,
                  totalPages: 1,
                  summary: {
                    amount: '178.57',
                    by_method: [
                      { payment_method: 'CASH', count: 1, amount: '178.57' },
                    ],
                  },
                },
              },
            },
            empty: {
              summary: 'No matching payments',
              value: {
                data: [],
                meta: {
                  page: 1,
                  limit: 10,
                  total: 0,
                  totalPages: 0,
                  summary: { amount: '0', by_method: [] },
                },
              },
            },
          },
        },
      },
    }),
  );
}

export function FindPaymentByOrderDocs() {
  return applyDecorators(
    ApiOperation({
      summary: "Get an order's payment (supervisors and superadmins).",
      description: DISCOUNT_NOTE,
    }),
    idParam('Order UUID.'),
    ApiResponse({
      status: 200,
      description: 'The payment for the order.',
      content: { 'application/json': { example: paymentReadExample } },
    }),
    ApiResponse({
      status: 404,
      description: 'The order has no payment.',
    }),
  );
}

export function FindOnePaymentDocs() {
  return applyDecorators(
    ApiOperation({
      summary: 'Get a payment (supervisors and superadmins).',
      description: DISCOUNT_NOTE,
    }),
    idParam('Payment UUID.'),
    ApiResponse({
      status: 200,
      description: 'The payment.',
      content: { 'application/json': { example: paymentReadExample } },
    }),
    ApiResponse({ status: 404, description: 'Payment not found.' }),
  );
}
