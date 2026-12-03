import { Injectable } from '@nestjs/common';
import { OrderStatus, PaymentStatus, Prisma } from '@prisma/client';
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

/** Create sets the subtotal and total; a discount changes only the total. */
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

/** Statuses an order can't be paid from, so an UNPAID filter leaves them out. */
const NEVER_PAID_STATUSES: OrderStatus[] = [
  OrderStatus.CANCELLED,
  OrderStatus.VOIDED,
];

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
      // Drafts have no payment yet and cancelled/voided orders will never be paid.
      status: {
        notIn: [OrderStatus.DRAFT, OrderStatus.CANCELLED, OrderStatus.VOIDED],
      },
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

  /** Throws P2025 when the order is a draft, cancelled, voided, or no longer unpaid. */
  markPaid(orderId: string, tx: Prisma.TransactionClient) {
    return tx.order.update({
      where: {
        order_id: orderId,
        payment_status: PaymentStatus.UNPAID,
        status: {
          notIn: [OrderStatus.DRAFT, OrderStatus.CANCELLED, OrderStatus.VOIDED],
        },
      },
      data: { payment_status: PaymentStatus.PAID, modified_at: new Date() },
    });
  }

  /** Throws P2025 when the order is no longer paid. */
  markRefunded(orderId: string, tx: Prisma.TransactionClient) {
    return tx.order.update({
      where: {
        order_id: orderId,
        payment_status: PaymentStatus.PAID,
      },
      data: { payment_status: PaymentStatus.REFUNDED, modified_at: new Date() },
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
    // A cancelled or voided order will never be paid, so it isn't "unpaid".
    // NOT rather than a status condition: findOverview sets `status` per
    // status count, which would otherwise overwrite this exclusion.
    ...(payment_status === PaymentStatus.UNPAID
      ? { NOT: { status: { in: NEVER_PAID_STATUSES } } }
      : {}),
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
