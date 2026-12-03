import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
} from '@nestjs/common';
import {
  OrderChannel,
  OrderStatus,
  PaymentStatus,
  Prisma,
} from '@prisma/client';
import { assertExists } from '../../../shared/assertions/assert-exists';
import { assertValidPagination } from '../../../shared/assertions/assert-valid-pagination';
import { FindAllOrdersDTO } from './dto/find-all-orders.dto';
import { FindUnpaidTodayOrdersDTO } from './dto/find-unpaid-today-orders.dto';
import {
  OrdersRepository,
  type OrderTotals,
  type SavedOrder,
} from './orders.repository';
import { isPlatformChannel } from '../../billing/payments/payment-rules';
import { CreateOrderDTO } from './dto/create-order.dto';

@Injectable()
export class OrdersService {
  private readonly logger = new Logger(OrdersService.name);

  constructor(private readonly repository: OrdersRepository) {}

  async create(
    actorId: string,
    dto: CreateOrderDTO,
    tx: Prisma.TransactionClient,
  ) {
    this.logger.debug(`Creating order initiated by actorId=${actorId}`);

    this.assertChannelReferences(dto);

    const { orderDate, orderNumber } =
      await this.repository.nextOrderNumber(tx);

    const orderCode = `ORD-${String(orderNumber).padStart(5, '0')}`;

    const order = await this.repository.create(
      dto,
      { actorId, orderDate, orderNumber, orderCode },
      tx,
    );

    this.logger.log(`Actor ${actorId} created order ${order.order_id}.`);

    return order;
  }

  /** All orders for the back-office list, newest first, with per-status counts. */
  async findOverview(query: FindAllOrdersDTO) {
    const { page, limit, status, search, payment_status, from, to } = query;
    // YYYY-MM-DD strings compare in calendar order.
    if (from !== undefined && to !== undefined && from > to) {
      throw new BadRequestException('from must be on or before to.');
    }
    const skip = (page - 1) * limit;
    this.logger.debug(`Listing all orders: skip=${skip}, take=${limit}`);
    assertValidPagination(skip, this.logger);

    const { orders, total, counts } = await this.repository.findOverview(
      {
        search,
        payment_status,
        // Order dates are stored as Manila calendar dates (midnight UTC).
        from: from ? new Date(`${from}T00:00:00.000Z`) : undefined,
        to: to ? new Date(`${to}T00:00:00.000Z`) : undefined,
      },
      status,
      skip,
      limit,
    );

    this.logger.log(
      `Listed all orders: returned=${orders.length}, total=${total}`,
    );
    return {
      data: orders,
      meta: {
        page,
        limit,
        total,
        totalPages: Math.ceil(total / limit),
        counts,
      },
    };
  }

  async findUnpaidToday({ page, limit, search }: FindUnpaidTodayOrdersDTO) {
    const skip = (page - 1) * limit;
    assertValidPagination(skip, this.logger);
    const today = new Date().toLocaleDateString('en-CA', {
      timeZone: 'Asia/Manila',
    });
    const { orders, total } = await this.repository.findUnpaid(
      new Date(`${today}T00:00:00.000Z`),
      search,
      skip,
      limit,
    );

    this.logger.log(
      `Listed unpaid orders: date=${today}, returned=${orders.length}, total=${total}`,
    );

    return {
      data: orders,
      meta: { page, limit, total, totalPages: Math.ceil(total / limit) },
    };
  }

  async findOne(orderId: string, tx?: Prisma.TransactionClient) {
    this.logger.debug(`Finding order ${orderId}`);

    const order = await this.repository.findOneDetailedById(orderId, tx);
    assertExists(order, 'Order', orderId, this.logger);

    this.logger.log(
      `Found order ${orderId}, createdAt: ${order.created_at.toDateString()}`,
    );

    return order;
  }

  /**
   * Moves a draft to CONFIRMED. Order-flow creates the kitchen ticket and any
   * platform payment in the same transaction.
   */
  async confirm(
    orderId: string,
    actorId: string,
    tx?: Prisma.TransactionClient,
  ) {
    this.logger.debug(`Confirming order ${orderId}`);

    const order = await this.repository.findOneDetailedById(orderId, tx);
    assertExists(order, 'Order', orderId, this.logger);

    this.assertConfirmable(order);

    const confirmedOrder = await this.repository.updateStatus(
      orderId,
      OrderStatus.CONFIRMED,
      OrderStatus.DRAFT,
      { confirmed_at: new Date() },
      tx,
    );

    this.logger.log(`Actor ${actorId} confirmed order ${orderId}.`);

    return confirmedOrder;
  }

  async prepare(orderId: string, tx?: Prisma.TransactionClient) {
    this.logger.debug(`Preparing order ${orderId}`);
    const order = await this.repository.findOneById(orderId, tx);
    assertExists(order, 'Order', orderId, this.logger);

    if (order.status !== OrderStatus.CONFIRMED) {
      this.logger.warn(
        `Cannot mark order ${orderId} as preparing, status=${order.status}`,
      );

      throw new ConflictException({
        code: 'ORDER_INVALID_STATUS',
        message: 'Cannot mark order as preparing. Order is not confirmed.',
      });
    }

    const updated = await this.repository.updateStatus(
      orderId,
      OrderStatus.PREPARING,
      order.status,
      {},
      tx,
    );

    this.logger.log(`Order ${updated.order_id} set to ${updated.status}`);
    return updated;
  }

  async complete(orderId: string, tx?: Prisma.TransactionClient) {
    this.logger.debug(`Completing order ${orderId}`);
    const order = await this.repository.findOneById(orderId, tx);
    assertExists(order, 'Order', orderId, this.logger);

    if (order.status !== OrderStatus.PREPARING) {
      this.logger.warn(
        `Cannot complete order ${orderId}, status=${order.status}`,
      );

      throw new ConflictException({
        code: 'ORDER_INVALID_STATUS',
        message: 'Cannot complete order. Order is not preparing.',
      });
    }

    const updated = await this.repository.updateStatus(
      orderId,
      OrderStatus.COMPLETED,
      order.status,
      { completed_at: new Date() },
      tx,
    );

    this.logger.log(
      `Completed order ${updated.order_id}, time=${updated.completed_at?.toISOString()}`,
    );
    return updated;
  }

  /**
   * Rejects platform, paid/refunded, or non-voidable orders. Order-flow calls
   * this before touching the ticket, so the error names the order's state.
   */
  assertVoidable(order: {
    order_id: string;
    status: OrderStatus;
    order_channel: OrderChannel;
    payment_status: PaymentStatus;
  }) {
    if (isPlatformChannel(order.order_channel)) {
      this.logger.warn(
        `Order ${order.order_id} is a ${order.order_channel} order and cannot be voided.`,
      );

      throw new BadRequestException({
        code: 'VOID_NOT_ALLOWED_FOR_PLATFORM',
        message: `${order.order_channel} orders cannot be voided.`,
      });
    }

    if (order.status === OrderStatus.VOIDED) {
      this.logger.warn(`Order ${order.order_id} is already voided.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_VOIDED',
        message: 'Order is already voided.',
      });
    }

    if (
      order.status !== OrderStatus.DRAFT &&
      order.status !== OrderStatus.CONFIRMED
    ) {
      this.logger.warn(
        `Cannot void order ${order.order_id}, status=${order.status}`,
      );

      throw new ConflictException({
        code: 'ORDER_INVALID_STATUS',
        message: `Order cannot be voided since it is already ${order.status}.`,
      });
    }

    if (order.payment_status === PaymentStatus.PAID) {
      this.logger.warn(`Order ${order.order_id} is already paid.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_PAID',
        message: 'Paid orders cannot be voided; refund or cancel instead.',
      });
    }

    if (order.payment_status === PaymentStatus.REFUNDED) {
      this.logger.warn(`Order ${order.order_id} is already refunded.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_REFUNDED',
        message: 'Refunded orders cannot be voided.',
      });
    }
  }

  async voidOrder(
    orderId: string,
    actorId: string,
    tx?: Prisma.TransactionClient,
  ) {
    // draft, confirmed only
    this.logger.debug(`Voiding order ${orderId}`);
    const order = await this.findOne(orderId, tx);
    this.assertVoidable(order);

    const updated = await this.repository.updateStatus(
      orderId,
      OrderStatus.VOIDED,
      order.status,
      {
        voided_at: new Date(),
        voided_by: { connect: { user_id: actorId } },
      },
      tx,
    );

    this.logger.log(
      `Actor ${actorId} voided order ${updated.order_id}, time=${updated.voided_at?.toISOString() ?? ''}`,
    );

    return updated;
  }

  /**
   * Rejects an order that is already cancelled, completed, or voided. Order-flow
   * calls this before touching the ticket, so the error names the order's state.
   */
  assertCancellable(order: { order_id: string; status: OrderStatus }) {
    if (order.status === OrderStatus.CANCELLED) {
      this.logger.warn(`Order ${order.order_id} is already cancelled.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_CANCELLED',
        message: 'Order is already cancelled.',
      });
    }

    if (order.status === OrderStatus.COMPLETED) {
      this.logger.warn(`Order ${order.order_id} is already completed.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_COMPLETED',
        message: 'Cannot cancel order. Order is already completed.',
      });
    }

    if (order.status === OrderStatus.VOIDED) {
      this.logger.warn(`Order ${order.order_id} is already voided.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_VOIDED',
        message: 'Cannot cancel order. Order is already voided.',
      });
    }
  }

  /** Cancels a confirmed or preparing order. Drafts go through cancelDraft. */
  async cancel(
    orderId: string,
    actorId: string,
    reason: string,
    tx?: Prisma.TransactionClient,
  ) {
    this.logger.debug(`Cancelling order ${orderId}, actor=${actorId}`);

    const order = await this.repository.findOneById(orderId, tx);
    assertExists(order, 'Order', orderId, this.logger);
    this.assertCancellable(order);

    if (order.status === OrderStatus.DRAFT) {
      this.logger.warn(`Order ${orderId} is a draft; use cancelDraft.`);

      throw new ConflictException({
        code: 'ORDER_IS_DRAFT',
        message: 'Draft orders are cancelled without a ticket.',
      });
    }

    // only updates if nobody completed or cancelled it since the check above
    const cancelledOrder = await this.repository.updateStatus(
      orderId,
      OrderStatus.CANCELLED,
      [OrderStatus.CONFIRMED, OrderStatus.PREPARING],
      {
        cancelled_at: new Date(),
        cancellation_reason: reason.trim(),
        cancelled_by: { connect: { user_id: actorId } },
      },
      tx,
    );

    this.logger.log(`Actor ${actorId} cancelled order ${orderId}.`);

    return cancelledOrder;
  }

  /**
   * Payments checks the order is payable before calling this; the guarded
   * update only stops a second payment that raced past those checks.
   */
  async markPaid(orderId: string, tx: Prisma.TransactionClient) {
    this.logger.debug(`Marking order ${orderId} as paid`);

    const paidOrder = await this.repository.markPaid(orderId, tx);

    this.logger.log(`Order ${orderId} marked as paid.`);

    return paidOrder;
  }

  /**
   * Payments checks the payment is refundable before calling this; the guarded
   * update only stops a second refund that raced past those checks.
   */
  async markRefunded(orderId: string, tx: Prisma.TransactionClient) {
    this.logger.debug(`Marking order ${orderId} as refunded`);

    const refundedOrder = await this.repository.markRefunded(orderId, tx);

    this.logger.log(`Order ${orderId} marked as refunded.`);

    return refundedOrder;
  }

  /**
   * Create sets the subtotal and total; a discount sets only the total.
   * The guarded update refuses once the order is paid.
   */
  async setTotals(
    orderId: string,
    totals: OrderTotals,
    tx: Prisma.TransactionClient,
  ) {
    this.logger.debug(`Setting totals for order ${orderId}`);

    const updatedOrder = await this.repository.setTotals(orderId, totals, tx);

    this.logger.log(
      `Order ${orderId} totals set: subtotal=${updatedOrder.subtotal.toFixed(2)}, total=${updatedOrder.total.toFixed(2)}`,
    );

    return updatedOrder;
  }

  async cancelDraft(
    orderId: string,
    actorId: string,
    tx?: Prisma.TransactionClient,
  ) {
    this.logger.debug(`Cancelling draft order ${orderId}, actor=${actorId}`);

    const order = await this.repository.findOneById(orderId, tx);
    assertExists(order, 'Order', orderId, this.logger);
    this.assertCancellable(order);

    if (order.status !== OrderStatus.DRAFT) {
      this.logger.warn(
        `Order ${orderId} cannot be cancelled as a draft. Status is ${order.status}.`,
      );

      throw new ConflictException({
        code: 'ORDER_NOT_DRAFT',
        message: 'Only draft orders can be cancelled without a ticket.',
      });
    }

    const cancelledOrder = await this.repository.cancelDraft(
      orderId,
      actorId,
      tx,
    );

    this.logger.log(`Actor ${actorId} cancelled draft order ${orderId}.`);

    return cancelledOrder;
  }

  private assertChannelReferences(dto: CreateOrderDTO) {
    const isPlatform = isPlatformChannel(dto.order_channel);
    const hasPlatformReferences =
      dto.merchant_store_reference && dto.external_order_reference;

    if (isPlatform && !hasPlatformReferences) {
      this.logger.warn(
        `${dto.order_channel} order has no store or order reference.`,
      );

      throw new BadRequestException({
        code: 'EMPTY_DELIVERY_REFERENCES',
        message: 'Platform store and order references are required.',
      });
    }

    if (dto.order_channel === OrderChannel.DINE_IN && !dto.table_reference) {
      this.logger.warn('Dine-in order has no table reference.');
      throw new BadRequestException({
        code: 'DINE_IN_NO_TABLE_REFERENCE',
        message: 'Dine-in requires a table reference.',
      });
    }
  }

  private assertConfirmable(order: SavedOrder) {
    if (order.status !== OrderStatus.DRAFT) {
      this.logger.warn(
        `Order ${order.order_id} cannot be confirmed. Status is ${order.status}.`,
      );

      throw new ConflictException({
        code: 'ORDER_NOT_CONFIRMABLE',
        message: 'Order status must be draft to confirm the order.',
      });
    }

    // tickets are only created on confirm, so a draft with one is corrupted
    if (order.kitchen_tickets_order) {
      this.logger.error(`Draft order ${order.order_id} already has a ticket.`);

      throw new ConflictException({
        code: 'DRAFT_ORDER_HAS_TICKET',
        message: 'Draft order unexpectedly has a ticket; repair is required.',
      });
    }
  }
}
