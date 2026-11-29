import {
  ConflictException,
  Injectable,
  ServiceUnavailableException,
} from '@nestjs/common';
import { OrderStatus, PaymentStatus, Prisma } from '@prisma/client';
import { setTimeout as delay } from 'node:timers/promises';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import type { CreateOrderDTO } from './dto/create-order.dto';

const includeOrder = {
  order_items_order: {
    include: {
      order_item_modifiers_order_item: true,
    },
  },
  kitchen_tickets_order: true,
  discount_order: true,
} satisfies Prisma.OrderInclude;

export type SavedOrder = Prisma.OrderGetPayload<{
  include: typeof includeOrder;
}>;

export type CreateOrderContext = {
  actorId: string;
  orderDate: Date;
  orderNumber: number;
  orderCode: string;
};

/** Subtotal is set on confirm; a discount changes only the total. */
export type OrderTotals = {
  subtotal?: Prisma.Decimal;
  total: Prisma.Decimal;
};

/** Filters for the back-office list. Dates are order_date values (Manila dates stored at midnight UTC). */
export type OrderOverviewFilters = {
  search?: string;
  payment_status?: PaymentStatus;
  from?: Date;
  to?: Date;
};

const ORDER_STATUSES = Object.values(OrderStatus);

@Injectable()
export class OrdersRepository {
  constructor(private readonly prisma: PrismaService) {}

  // ---------- Create ----------

  create(
    dto: CreateOrderDTO,
    context: CreateOrderContext,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    return tx.order.create({
      data: {
        ...dto,
        created_by_id: context.actorId,
        order_date: context.orderDate,
        order_number: context.orderNumber,
        order_code: context.orderCode,
      },
    });
  }

  createTicket(
    orderId: string,
    orderCode: string,
    ticketNumber: string,
    actorId: string,
    tx: Prisma.TransactionClient,
  ) {
    return tx.kitchenTicket.create({
      data: {
        order_id: orderId,
        order_code: orderCode,
        ticket_number: ticketNumber,
        created_by_id: actorId,
      },
    });
  }

  async nextOrderNumber(
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    const [{ order_date }] = await tx.$queryRaw<{ order_date: Date }[]>`
      SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date AS order_date`;

    const counter = await tx.orderDailyCounter.upsert({
      where: { order_date },
      create: { order_date, last_number: 1 },
      update: { last_number: { increment: 1 } },
    });

    return { orderDate: order_date, orderNumber: counter.last_number };
  }

  async nextTicketNumber(tx: Prisma.TransactionClient) {
    const [sequence] = await tx.$queryRaw<
      { number: bigint }[]
    >`SELECT nextval('kitchen_ticket_number_seq') AS number`.catch(
      (error: unknown) => {
        if (
          error instanceof Prisma.PrismaClientKnownRequestError &&
          error.code === 'P2010' &&
          error.meta?.code === '2200H'
        )
          throw new ConflictException('Ticket number capacity exhausted.');
        throw error;
      },
    );
    return sequence;
  }

  // ---------- Read ----------

  async findOneById(
    orderId: string,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    return tx.order.findUnique({
      where: { order_id: orderId },
    });
  }

  async findOneDetailedById(
    orderId: string,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    return tx.order.findUnique({
      where: { order_id: orderId },
      include: includeOrder,
    });
  }

  async findOverview(
    filters: OrderOverviewFilters,
    status: OrderStatus | undefined,
    skip: number,
    take: number,
  ) {
    // Everything except status, which the per-status counts below vary.
    const where = overviewWhere(filters);
    const [orders, ...perStatus] = await this.prisma.$transaction(
      [
        this.prisma.order.findMany({
          where: { ...where, ...(status ? { status } : {}) },
          skip,
          take,
          orderBy: [{ created_at: 'desc' }, { order_id: 'asc' }],
        }),
        ...ORDER_STATUSES.map((value) =>
          this.prisma.order.count({ where: { ...where, status: value } }),
        ),
      ],
      { isolationLevel: Prisma.TransactionIsolationLevel.RepeatableRead },
    );
    // Per-status counts honour every other filter, so a client can label each
    // status tab from a single response.
    const counts = Object.fromEntries(
      ORDER_STATUSES.map((value, i) => [value, perStatus[i]]),
    ) as Record<OrderStatus, number>;
    const all = perStatus.reduce((sum, count) => sum + count, 0);
    return {
      orders,
      total: status ? counts[status] : all,
      counts: { all, ...counts },
    };
  }

  /** A page of confirmed orders still awaiting payment on one order_date, oldest first. */
  async findUnpaid(
    orderDate: Date,
    search: string | undefined,
    skip: number,
    take: number,
  ) {
    const where: Prisma.OrderWhereInput = {
      ...overviewWhere({ search, from: orderDate, to: orderDate }),
      payment_status: PaymentStatus.UNPAID,
      // Drafts have no payment yet and cancelled orders will never be paid.
      status: { notIn: [OrderStatus.DRAFT, OrderStatus.CANCELLED] },
    };
    const [orders, total] = await this.prisma.$transaction(
      [
        this.prisma.order.findMany({
          where,
          skip,
          take,
          orderBy: [{ created_at: 'asc' }, { order_id: 'asc' }],
        }),
        this.prisma.order.count({ where }),
      ],
      { isolationLevel: Prisma.TransactionIsolationLevel.RepeatableRead },
    );
    return { orders, total };
  }

  // ---------- Update ----------

  update(
    orderId: string,
    data: Prisma.OrderUncheckedUpdateInput,
    tx: Prisma.TransactionClient,
  ) {
    return tx.order.update({
      where: { order_id: orderId },
      data,
      include: includeOrder,
    });
  }

  async updateStatus(
    orderId: string,
    newStatus: OrderStatus,
    expectedStatus: OrderStatus | OrderStatus[],
    extraData: Prisma.OrderUpdateInput,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    const expected = Array.isArray(expectedStatus)
      ? expectedStatus
      : [expectedStatus];

    return tx.order.update({
      where: {
        order_id: orderId,
        // only updates if the order is in one of the expected statuses
        status: { in: expected },
      },
      data: {
        ...extraData,
        status: newStatus,
        modified_at: new Date(),
      },
      include: includeOrder,
    });
  }

  async updatePaymentStatus(
    orderId: string,
    newStatus: PaymentStatus,
    expectedStatus: OrderStatus,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    return tx.order.update({
      where: {
        order_id: orderId,
        status: expectedStatus,
      },
      data: {
        payment_status: newStatus,
      },
    });
  }

  /** Throws P2025 when the order is no longer a draft. */
  cancelDraft(
    orderId: string,
    actorId: string,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    const now = new Date();

    return tx.order.update({
      where: { order_id: orderId, status: OrderStatus.DRAFT },
      data: {
        status: OrderStatus.CANCELLED,
        cancelled_at: now,
        cancelled_by_id: actorId,
        modified_at: now,
      },
      include: includeOrder,
    });
  }

  /** Throws P2025 when the order is a draft, cancelled, or no longer unpaid. */
  markPaid(orderId: string, tx: Prisma.TransactionClient) {
    return tx.order.update({
      where: {
        order_id: orderId,
        payment_status: PaymentStatus.UNPAID,
        status: { notIn: [OrderStatus.DRAFT, OrderStatus.CANCELLED] },
      },
      data: { payment_status: PaymentStatus.PAID, modified_at: new Date() },
    });
  }

  /** Throws P2025 once the order is paid, since the amount due is settled. */
  setTotals(
    orderId: string,
    totals: OrderTotals,
    tx: Prisma.TransactionClient,
  ) {
    return tx.order.update({
      where: { order_id: orderId, payment_status: PaymentStatus.UNPAID },
      data: { ...totals, modified_at: new Date() },
    });
  }

  // ---------- Transactions ----------

  // Serialization retries rerun the entire transaction, never a partial confirmation.
  async transaction<T>(
    work: (tx: Prisma.TransactionClient) => Promise<T>,
  ): Promise<T> {
    for (let attempt = 0; attempt < 5; attempt++) {
      try {
        return await this.prisma.$transaction(work, {
          isolationLevel: Prisma.TransactionIsolationLevel.Serializable,
        });
      } catch (error) {
        if (!isRetryableConflict(error)) throw error;
        if (attempt === 4)
          throw new ConflictException({
            statusCode: 409,
            error: 'Conflict',
            code: 'ORDER_RETRY_REQUIRED',
            message: 'Concurrent order request; retry using the same order ID.',
          });
        // Avoid immediate retry storms when multiple terminals confirm at once.
        await delay(10 * 2 ** attempt + Math.floor(Math.random() * 10));
      }
    }
    throw new ServiceUnavailableException();
  }
}

function isRetryableConflict(error: unknown): boolean {
  if (error instanceof Prisma.PrismaClientKnownRequestError)
    return ['P2034', 'P2002'].includes(error.code);

  // The pg adapter can surface a COMMIT failure before Prisma wraps it as
  // P2034. Retry only explicit serialization/deadlock errors, never ambiguous
  // connection failures whose commit outcome is unknown.
  if (
    !(error instanceof Error) ||
    error.name !== 'DriverAdapterError' ||
    !('cause' in error)
  )
    return false;
  const cause: unknown = error.cause;
  return (
    typeof cause === 'object' &&
    cause !== null &&
    'kind' in cause &&
    cause.kind === 'TransactionWriteConflict' &&
    'originalCode' in cause &&
    (cause.originalCode === '40001' || cause.originalCode === '40P01')
  );
}

function overviewWhere({
  search,
  payment_status,
  from,
  to,
}: OrderOverviewFilters): Prisma.OrderWhereInput {
  return {
    ...(search
      ? { order_code: { contains: search, mode: 'insensitive' as const } }
      : {}),
    ...(payment_status ? { payment_status } : {}),
    ...(from || to
      ? {
          order_date: {
            ...(from ? { gte: from } : {}),
            ...(to ? { lte: to } : {}),
          },
        }
      : {}),
  };
}
