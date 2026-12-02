import { applyDecorators } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiTags,
  ApiParam,
  ApiOperation,
  ApiResponse,
} from '@nestjs/swagger';
import {
  OrderResponseDTO,
  OrdersPageResponseDTO,
  UnpaidOrdersPageResponseDTO,
} from '../dto/order-response.dto';

export function OrdersDocs() {
  return applyDecorators(
    ApiTags('Orders'),
    ApiBearerAuth(),
    ApiResponse({
      status: 400,
      description:
        'Invalid UUID or body, unavailable menu data, or missing channel references.',
    }),
    ApiResponse({
      status: 401,
      description: 'Missing, invalid or expired bearer session.',
    }),
    ApiResponse({ status: 403, description: 'Role access denied.' }),
    ApiResponse({
      status: 404,
      description: 'Order not found.',
    }),
    ApiResponse({
      status: 409,
      description:
        'The order is in the wrong state for this action, or the record already exists.',
    }),
  );
}

export function FindOneOrderDocs() {
  return applyDecorators(
    ApiOperation({
      summary: 'Get an order by UUID',
      description:
        'Returns the saved order with items and kitchen ticket in any status. Kitchen head and kitchen staff may also read orders.',
    }),
    ApiParam({
      name: 'orderId',
      format: 'uuid',
      description: 'Order UUID.',
    }),
    ApiResponse({ status: 200, type: OrderResponseDTO }),
  );
}

export function CreateOrderDocs() {
  return applyDecorators(
    ApiOperation({
      summary: 'Create an order draft',
      description:
        "Requires a channel and 1-100 lines. Lines may contain menu items from multiple active brands in one order and kitchen ticket. Each line is priced from the current menu (the channel price for GRABFOOD/FOODPANDA), and those prices, the subtotal and the total are frozen here; confirm never reprices. The order code is ORD- plus the day's Asia/Manila order number, shared across every brand. DINE_IN requires a table reference (400 DINE_IN_NO_TABLE_REFERENCE); GRABFOOD/FOODPANDA require store and external order references (400 EMPTY_DELIVERY_REFERENCES). An unavailable menu item or modifier is 400 (UNAVAILABLE_MENU_ITEM, MENU_ITEM_NO_ACTIVE_RECIPE, MENU_ITEM_NOT_ON_CHANNEL, MENU_ITEM_UNAVAILABLE_ON_CHANNEL, MODIFIER_NOT_ACTIVE, MODIFIER_NOT_ON_MENU_ITEM).",
    }),
    ApiResponse({
      status: 201,
      type: OrderResponseDTO,
      description:
        'The created draft with its lines, subtotal and total. It is UNPAID and has no kitchen ticket until it is confirmed.',
    }),
    ApiResponse({ status: 404, description: 'Menu item not found.' }),
    ApiResponse({
      status: 409,
      description:
        'DUPLICATE_RESOURCE when a GrabFood or Foodpanda order with the same store and order references already exists.',
    }),
  );
}

export function ConfirmOrderDocs() {
  return applyDecorators(
    ApiOperation({
      summary: 'Confirm an order and create its kitchen ticket',
      description:
        'Confirms a draft and creates its QUEUED kitchen ticket in one transaction. Prices and totals were already fixed when the draft was created. Dine-in and takeaway orders stay UNPAID until a payment is recorded. GrabFood and Foodpanda orders get a PLATFORM_SETTLED payment for the total and are marked PAID. Confirming an order that is no longer a draft returns 409 ORDER_NOT_CONFIRMABLE. Send no body.',
    }),
    ApiParam({
      name: 'orderId',
      format: 'uuid',
      description: 'Order UUID.',
    }),
    ApiResponse({
      status: 200,
      type: OrderResponseDTO,
      description:
        'The confirmed order with its kitchen ticket and payment status.',
    }),
    ApiResponse({
      status: 409,
      description:
        'ORDER_NOT_CONFIRMABLE when the order is no longer a draft, or TICKET_NUMBERS_EXHAUSTED when the ticket sequence has run out.',
    }),
  );
}

export function CancelOrderDocs() {
  return applyDecorators(
    ApiOperation({
      summary: 'Cancel an order (supervisor, superadmin)',
      description:
        'A draft is cancelled on its own; the body is optional and any reason is ignored. An order with a kitchen ticket is cancelled together with its ticket in one transaction and requires cancellation_reason (400 CANCELLATION_REASON_REQUIRED). Completed orders and handed-over tickets cannot be cancelled. No refund is performed.',
    }),
    ApiParam({
      name: 'orderId',
      format: 'uuid',
      description: 'Order UUID.',
    }),
    ApiResponse({
      status: 200,
      type: OrderResponseDTO,
      description:
        'The cancelled order with its actor and timestamp, and its cancelled kitchen ticket if it had one.',
    }),
  );
}

export function VoidOrderDocs() {
  return applyDecorators(
    ApiOperation({
      summary: 'Void an order (cashier, supervisor, superadmin)',
      description:
        'Voids an unpaid non-platform draft on its own, or a confirmed order together with its QUEUED or ACKNOWLEDGED kitchen ticket in one transaction. Platform orders (400 VOID_NOT_ALLOWED_FOR_PLATFORM), paid/refunded orders (409 ORDER_ALREADY_PAID / ORDER_ALREADY_REFUNDED), and orders/tickets already in preparation or finished (409) cannot be voided. Send no body.',
    }),
    ApiParam({
      name: 'orderId',
      format: 'uuid',
      description: 'Order UUID.',
    }),
    ApiResponse({
      status: 200,
      type: OrderResponseDTO,
      description:
        'The voided order with its actor and timestamp, and its voided kitchen ticket if it had one.',
    }),
    ApiResponse({
      status: 400,
      description:
        'VOID_NOT_ALLOWED_FOR_PLATFORM for GrabFood/Foodpanda orders.',
    }),
    ApiResponse({
      status: 404,
      description: 'ORDER_NOT_FOUND when the order does not exist.',
    }),
    ApiResponse({
      status: 409,
      description:
        'ORDER_ALREADY_VOIDED, ORDER_INVALID_STATUS, ORDER_ALREADY_PAID, ORDER_ALREADY_REFUNDED, or KITCHEN_TICKET_INVALID_STATUS.',
    }),
  );
}

export function FindAllOrdersDocs() {
  return applyDecorators(
    ApiTags('Orders'),
    ApiBearerAuth(),
    ApiOperation({
      summary: 'List orders',
      description:
        'For the back-office orders list. Paginated with page (default 1) and limit (default 10, maximum 100). Optional search (order_code, case-insensitive partial), status, payment_status and an Asia/Manila from/to order_date range; filters combine using AND. payment_status=UNPAID leaves out CANCELLED and VOIDED orders, which will never be paid, from the rows and every count. Sorted by created_at descending, then order_id ascending. Rows have no lines or kitchen ticket; read one order through GET /orders/{orderId} for those.',
    }),
    ApiResponse({
      status: 200,
      type: OrdersPageResponseDTO,
      description:
        'A page of orders plus pagination meta with per-status counts. Returns an empty data array when nothing matches.',
    }),
    ApiResponse({
      status: 400,
      description: 'Invalid query parameters, or from after to.',
    }),
    ApiResponse({
      status: 401,
      description: 'Missing, invalid or expired bearer session.',
    }),
    ApiResponse({ status: 403, description: 'Role access denied.' }),
  );
}

export function FindUnpaidTodayOrdersDocs() {
  return applyDecorators(
    ApiTags('Orders'),
    ApiBearerAuth(),
    ApiOperation({
      summary: "List today's unpaid orders",
      description:
        'Orders whose order_date is today in Asia/Manila and whose payment_status is UNPAID. Drafts and cancelled orders are excluded. Paginated with page (default 1) and limit (default 10, maximum 100); optional search is a case-insensitive partial match on order_code. Sorted by created_at ascending, then order_id ascending, so the longest-waiting order comes first. Rows have the same shape as GET /orders.',
    }),
    ApiResponse({
      status: 200,
      type: UnpaidOrdersPageResponseDTO,
      description:
        "A page of today's unpaid orders plus pagination meta. Returns an empty data array when nothing matches.",
    }),
    ApiResponse({ status: 400, description: 'Invalid query parameters.' }),
    ApiResponse({
      status: 401,
      description: 'Missing, invalid or expired bearer session.',
    }),
    ApiResponse({ status: 403, description: 'Role access denied.' }),
  );
}
