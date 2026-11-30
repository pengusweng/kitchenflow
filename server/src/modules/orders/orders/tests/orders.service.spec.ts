import {
  BadRequestException,
  ConflictException,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import {
  OrderChannel,
  OrderStatus,
  PaymentStatus,
  Prisma,
} from '@prisma/client';
import { PrismaService } from '../../../../shared/prisma/prisma.service';
import { CreateOrderDTO } from '../dto/create-order.dto';
import { OrdersRepository } from '../orders.repository';
import { OrdersService } from '../orders.service';

describe('OrdersService', () => {
  const orderId = 'order';
  const actorId = 'cashier';
  const tx = {} as Prisma.TransactionClient;
  const orderDate = new Date('2026-11-30T00:00:00.000Z');

  let repository: {
    create: jest.Mock;
    nextOrderNumber: jest.Mock;
    findOneById: jest.Mock;
    findOneDetailedById: jest.Mock;
    updateStatus: jest.Mock;
    cancelDraft: jest.Mock;
    markPaid: jest.Mock;
    markRefunded: jest.Mock;
    setTotals: jest.Mock;
  };
  let service: OrdersService;

  function order(overrides: object = {}) {
    return {
      order_id: orderId,
      order_code: 'ORD-00012',
      order_channel: OrderChannel.DINE_IN,
      status: OrderStatus.DRAFT,
      payment_status: PaymentStatus.UNPAID,
      kitchen_tickets_order: null,
      created_at: new Date('2026-11-30T02:00:00.000Z'),
      ...overrides,
    };
  }

  function dineIn(overrides: Partial<CreateOrderDTO> = {}): CreateOrderDTO {
    return {
      order_channel: OrderChannel.DINE_IN,
      table_reference: 'T1',
      ...overrides,
    };
  }

  function expectNoStatusWrite() {
    expect(repository.updateStatus).not.toHaveBeenCalled();
    expect(repository.cancelDraft).not.toHaveBeenCalled();
  }

  beforeEach(() => {
    jest.spyOn(Logger.prototype, 'debug').mockImplementation();
    jest.spyOn(Logger.prototype, 'log').mockImplementation();
    jest.spyOn(Logger.prototype, 'warn').mockImplementation();
    jest.spyOn(Logger.prototype, 'error').mockImplementation();

    repository = {
      create: jest.fn((dto: CreateOrderDTO) =>
        Promise.resolve(order({ ...dto })),
      ),
      nextOrderNumber: jest
        .fn()
        .mockResolvedValue({ orderDate, orderNumber: 12 }),
      findOneById: jest.fn().mockResolvedValue(order()),
      findOneDetailedById: jest.fn().mockResolvedValue(order()),
      updateStatus: jest.fn(
        (_id: string, status: OrderStatus, _from: unknown, data: object) =>
          Promise.resolve(order({ status, ...data })),
      ),
      cancelDraft: jest
        .fn()
        .mockResolvedValue(order({ status: OrderStatus.CANCELLED })),
      markPaid: jest
        .fn()
        .mockResolvedValue(order({ payment_status: PaymentStatus.PAID })),
      markRefunded: jest
        .fn()
        .mockResolvedValue(order({ payment_status: PaymentStatus.REFUNDED })),
      setTotals: jest.fn().mockResolvedValue(
        order({
          subtotal: new Prisma.Decimal('560.00'),
          total: new Prisma.Decimal('400.00'),
        }),
      ),
    };
    service = new OrdersService(repository as unknown as OrdersRepository);
  });

  afterEach(() => jest.restoreAllMocks());

  describe('create', () => {
    it('UT-ORD-001: saves a draft with the next daily order code, the actor and the request fields', async () => {
      const dto = dineIn({ notes: 'No onions' });

      await service.create(actorId, dto, tx);

      expect(repository.nextOrderNumber).toHaveBeenCalledWith(tx);
      expect(repository.create).toHaveBeenCalledWith(
        dto,
        {
          actorId,
          orderDate,
          orderNumber: 12,
          orderCode: 'ORD-00012',
        },
        tx,
      );
    });

    it.each([
      [1, 'ORD-00001'],
      [12, 'ORD-00012'],
      [99999, 'ORD-99999'],
      [123456, 'ORD-123456'],
    ])(
      'UT-ORD-002: formats order number %d as %s without truncating',
      async (orderNumber, orderCode) => {
        repository.nextOrderNumber.mockResolvedValue({
          orderDate,
          orderNumber,
        });

        await service.create(actorId, dineIn(), tx);

        expect(repository.create).toHaveBeenCalledWith(
          expect.anything(),
          expect.objectContaining({ orderNumber, orderCode }),
          tx,
        );
      },
    );

    it.each([
      {
        order_channel: OrderChannel.GRABFOOD,
        merchant_store_reference: undefined,
        external_order_reference: 'GF-12345',
      },
      {
        order_channel: OrderChannel.FOODPANDA,
        merchant_store_reference: 'FP-STORE-1',
        external_order_reference: undefined,
      },
    ])(
      'UT-ORD-003: rejects a $order_channel order without both platform references as EMPTY_DELIVERY_REFERENCES',
      async (dto) => {
        const result = service.create(actorId, dto, tx);

        await expect(result).rejects.toBeInstanceOf(BadRequestException);
        await expect(result).rejects.toMatchObject({
          response: { code: 'EMPTY_DELIVERY_REFERENCES' },
        });
        expect(repository.nextOrderNumber).not.toHaveBeenCalled();
        expect(repository.create).not.toHaveBeenCalled();
      },
    );

    it('UT-ORD-004: rejects a dine-in order without a table reference as DINE_IN_NO_TABLE_REFERENCE', async () => {
      const result = service.create(
        actorId,
        dineIn({ table_reference: undefined }),
        tx,
      );

      await expect(result).rejects.toBeInstanceOf(BadRequestException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'DINE_IN_NO_TABLE_REFERENCE' },
      });
      expect(repository.nextOrderNumber).not.toHaveBeenCalled();
      expect(repository.create).not.toHaveBeenCalled();
    });

    it.each([
      { order_channel: OrderChannel.TAKEAWAY },
      {
        order_channel: OrderChannel.GRABFOOD,
        merchant_store_reference: 'GF-STORE-1',
        external_order_reference: 'GF-12345',
      },
    ])(
      'UT-ORD-005: saves a $order_channel order that needs no table reference',
      async (dto) => {
        await service.create(actorId, dto, tx);

        expect(repository.create).toHaveBeenCalledWith(
          dto,
          expect.anything(),
          tx,
        );
      },
    );
  });

  describe('findOne', () => {
    it('UT-ORD-006: returns the order with its lines, ticket and discount', async () => {
      await expect(service.findOne(orderId, tx)).resolves.toEqual(order());
      expect(repository.findOneDetailedById).toHaveBeenCalledWith(orderId, tx);
    });

    it('UT-ORD-007: returns ORDER_NOT_FOUND for a missing order', async () => {
      repository.findOneDetailedById.mockResolvedValue(null);
      const result = service.findOne(orderId);

      await expect(result).rejects.toBeInstanceOf(NotFoundException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'ORDER_NOT_FOUND' },
      });
    });
  });

  describe('confirm', () => {
    it('UT-ORD-008: moves a draft to CONFIRMED with its confirmation time', async () => {
      await service.confirm(orderId, actorId, tx);

      expect(repository.updateStatus).toHaveBeenCalledWith(
        orderId,
        OrderStatus.CONFIRMED,
        OrderStatus.DRAFT,
        { confirmed_at: expect.any(Date) as Date },
        tx,
      );
    });

    it.each([
      OrderStatus.CONFIRMED,
      OrderStatus.PREPARING,
      OrderStatus.COMPLETED,
      OrderStatus.CANCELLED,
    ])(
      'UT-ORD-009: rejects a %s order as ORDER_NOT_CONFIRMABLE without writing',
      async (status) => {
        repository.findOneDetailedById.mockResolvedValue(order({ status }));
        const result = service.confirm(orderId, actorId, tx);

        await expect(result).rejects.toBeInstanceOf(ConflictException);
        await expect(result).rejects.toMatchObject({
          response: { code: 'ORDER_NOT_CONFIRMABLE' },
        });
        expectNoStatusWrite();
      },
    );

    it('UT-ORD-010: rejects a draft that already has a ticket as DRAFT_ORDER_HAS_TICKET without writing', async () => {
      repository.findOneDetailedById.mockResolvedValue(
        order({ kitchen_tickets_order: { kitchen_ticket_id: 'ticket' } }),
      );
      const result = service.confirm(orderId, actorId, tx);

      await expect(result).rejects.toMatchObject({
        response: { code: 'DRAFT_ORDER_HAS_TICKET' },
      });
      expectNoStatusWrite();
    });

    it('UT-ORD-011: rejects a missing order as ORDER_NOT_FOUND without writing', async () => {
      repository.findOneDetailedById.mockResolvedValue(null);

      await expect(service.confirm(orderId, actorId, tx)).rejects.toMatchObject(
        { response: { code: 'ORDER_NOT_FOUND' } },
      );
      expectNoStatusWrite();
    });
  });

  describe('kitchen progress', () => {
    it.each([
      ['prepare', OrderStatus.CONFIRMED, OrderStatus.PREPARING, {}],
      [
        'complete',
        OrderStatus.PREPARING,
        OrderStatus.COMPLETED,
        { completed_at: expect.any(Date) as Date },
      ],
    ] as const)(
      'UT-ORD-012: %s moves a %s order to %s',
      async (method, from, to, data) => {
        repository.findOneById.mockResolvedValue(order({ status: from }));

        await expect(service[method](orderId, tx)).resolves.toMatchObject({
          status: to,
        });
        expect(repository.updateStatus).toHaveBeenCalledWith(
          orderId,
          to,
          from,
          data,
          tx,
        );
      },
    );

    it.each([
      ['prepare', OrderStatus.DRAFT],
      ['prepare', OrderStatus.PREPARING],
      ['complete', OrderStatus.CONFIRMED],
      ['complete', OrderStatus.CANCELLED],
    ] as const)(
      'UT-ORD-013: %s rejects a %s order as ORDER_INVALID_STATUS without writing',
      async (method, status) => {
        repository.findOneById.mockResolvedValue(order({ status }));
        const result = service[method](orderId, tx);

        await expect(result).rejects.toBeInstanceOf(ConflictException);
        await expect(result).rejects.toMatchObject({
          response: { code: 'ORDER_INVALID_STATUS' },
        });
        expectNoStatusWrite();
      },
    );
  });

  describe('cancel', () => {
    it.each([OrderStatus.CONFIRMED, OrderStatus.PREPARING])(
      'UT-ORD-014: cancels a %s order with its actor, trimmed reason and time',
      async (status) => {
        repository.findOneById.mockResolvedValue(order({ status }));

        await service.cancel(orderId, actorId, '  Customer left.  ', tx);

        expect(repository.updateStatus).toHaveBeenCalledWith(
          orderId,
          OrderStatus.CANCELLED,
          [OrderStatus.CONFIRMED, OrderStatus.PREPARING],
          {
            cancelled_at: expect.any(Date) as Date,
            cancellation_reason: 'Customer left.',
            cancelled_by: { connect: { user_id: actorId } },
          },
          tx,
        );
      },
    );

    it.each([
      [OrderStatus.CANCELLED, 'ORDER_ALREADY_CANCELLED'],
      [OrderStatus.COMPLETED, 'ORDER_ALREADY_COMPLETED'],
      [OrderStatus.DRAFT, 'ORDER_IS_DRAFT'],
    ])(
      'UT-ORD-015: rejects cancelling a %s order as %s without writing',
      async (status, code) => {
        repository.findOneById.mockResolvedValue(order({ status }));
        const result = service.cancel(orderId, actorId, 'Customer left.', tx);

        await expect(result).rejects.toBeInstanceOf(ConflictException);
        await expect(result).rejects.toMatchObject({ response: { code } });
        expectNoStatusWrite();
      },
    );

    it('UT-ORD-016: cancels a draft through cancelDraft in the given transaction', async () => {
      await expect(
        service.cancelDraft(orderId, actorId, tx),
      ).resolves.toMatchObject({ status: OrderStatus.CANCELLED });
      expect(repository.findOneById).toHaveBeenCalledWith(orderId, tx);
      expect(repository.cancelDraft).toHaveBeenCalledWith(orderId, actorId, tx);
    });

    it.each([
      [OrderStatus.CONFIRMED, 'ORDER_NOT_DRAFT'],
      [OrderStatus.PREPARING, 'ORDER_NOT_DRAFT'],
      [OrderStatus.COMPLETED, 'ORDER_ALREADY_COMPLETED'],
      [OrderStatus.CANCELLED, 'ORDER_ALREADY_CANCELLED'],
    ])(
      'UT-ORD-017: cancelDraft rejects a %s order as %s without writing',
      async (status, code) => {
        repository.findOneById.mockResolvedValue(order({ status }));
        const result = service.cancelDraft(orderId, actorId, tx);

        await expect(result).rejects.toBeInstanceOf(ConflictException);
        await expect(result).rejects.toMatchObject({
          response: { code },
        });
        expectNoStatusWrite();
      },
    );
  });

  describe('payment state and totals', () => {
    it('UT-ORD-018: marks the order PAID in the given transaction', async () => {
      await expect(service.markPaid(orderId, tx)).resolves.toMatchObject({
        payment_status: PaymentStatus.PAID,
      });
      expect(repository.markPaid).toHaveBeenCalledWith(orderId, tx);
    });

    it('UT-ORD-035: marks the order REFUNDED in the given transaction', async () => {
      await expect(service.markRefunded(orderId, tx)).resolves.toMatchObject({
        payment_status: PaymentStatus.REFUNDED,
      });
      expect(repository.markRefunded).toHaveBeenCalledWith(orderId, tx);
    });

    it('UT-ORD-019: saves the subtotal and total in the given transaction', async () => {
      const totals = {
        subtotal: new Prisma.Decimal('560.00'),
        total: new Prisma.Decimal('400.00'),
      };

      await service.setTotals(orderId, totals, tx);

      expect(repository.setTotals).toHaveBeenCalledWith(orderId, totals, tx);
    });
  });

  describe('voidOrder', () => {
    it.each([OrderStatus.DRAFT, OrderStatus.CONFIRMED])(
      'UT-ORD-036: voids an unpaid %s non-platform order with actor and timestamp',
      async (status) => {
        repository.findOneDetailedById.mockResolvedValue(order({ status }));

        await expect(
          service.voidOrder(orderId, actorId, tx),
        ).resolves.toMatchObject({ status: OrderStatus.VOIDED });
        expect(repository.updateStatus).toHaveBeenCalledWith(
          orderId,
          OrderStatus.VOIDED,
          status,
          {
            voided_at: expect.any(Date) as unknown,
            voided_by: { connect: { user_id: actorId } },
          },
          tx,
        );
      },
    );

    it.each([OrderChannel.GRABFOOD, OrderChannel.FOODPANDA])(
      'UT-ORD-037: rejects voiding a %s order as VOID_NOT_ALLOWED_FOR_PLATFORM without writing',
      async (order_channel) => {
        repository.findOneDetailedById.mockResolvedValue(
          order({ order_channel, status: OrderStatus.CONFIRMED }),
        );
        const result = service.voidOrder(orderId, actorId, tx);

        await expect(result).rejects.toBeInstanceOf(BadRequestException);
        await expect(result).rejects.toMatchObject({
          response: { code: 'VOID_NOT_ALLOWED_FOR_PLATFORM' },
        });
        expectNoStatusWrite();
      },
    );

    it.each([
      [{ status: OrderStatus.PREPARING }, 'ORDER_INVALID_STATUS'],
      [{ status: OrderStatus.COMPLETED }, 'ORDER_INVALID_STATUS'],
      [{ status: OrderStatus.CANCELLED }, 'ORDER_INVALID_STATUS'],
      [{ status: OrderStatus.VOIDED }, 'ORDER_ALREADY_VOIDED'],
      [
        { status: OrderStatus.CONFIRMED, payment_status: PaymentStatus.PAID },
        'ORDER_ALREADY_PAID',
      ],
      [
        {
          status: OrderStatus.CONFIRMED,
          payment_status: PaymentStatus.REFUNDED,
        },
        'ORDER_ALREADY_REFUNDED',
      ],
    ])(
      'UT-ORD-038: rejects voiding %o as %s without writing',
      async (overrides, code) => {
        repository.findOneDetailedById.mockResolvedValue(order(overrides));
        const result = service.voidOrder(orderId, actorId, tx);

        await expect(result).rejects.toBeInstanceOf(ConflictException);
        await expect(result).rejects.toMatchObject({ response: { code } });
        expectNoStatusWrite();
      },
    );
  });

  describe('listing', () => {
    const summary = {
      order_id: orderId,
      order_code: 'ORD-00001',
      status: OrderStatus.DRAFT,
    };
    const perStatus: Record<OrderStatus, number> = {
      DRAFT: 2,
      CONFIRMED: 3,
      PREPARING: 1,
      COMPLETED: 7,
      CANCELLED: 4,
      VOIDED: 0,
    };
    let root: {
      $transaction: jest.Mock;
      order: { findMany: jest.Mock; count: jest.Mock };
    };
    let overview: OrdersService;

    beforeEach(() => {
      root = {
        // The list and its counts run as one batched read.
        $transaction: jest.fn((queries: Promise<unknown>[]) =>
          Promise.all(queries),
        ),
        order: {
          findMany: jest.fn().mockResolvedValue([summary]),
          count: jest.fn(({ where }: { where: { status: OrderStatus } }) =>
            Promise.resolve(perStatus[where.status]),
          ),
        },
      };
      overview = new OrdersService(
        new OrdersRepository(root as unknown as PrismaService),
      );
    });

    it('UT-ORD-020: ANDs every filter, pages newest first and counts each status without the status filter', async () => {
      const result = await overview.findOverview({
        page: 2,
        limit: 5,
        search: 'ord-000',
        status: OrderStatus.CONFIRMED,
        payment_status: PaymentStatus.PAID,
        from: '2026-11-01',
        to: '2026-11-14',
      });

      const where = {
        order_code: { contains: 'ord-000', mode: 'insensitive' },
        payment_status: PaymentStatus.PAID,
        order_date: {
          gte: new Date('2026-11-01T00:00:00.000Z'),
          lte: new Date('2026-11-14T00:00:00.000Z'),
        },
      };
      expect(root.order.findMany).toHaveBeenCalledWith({
        where: { ...where, status: OrderStatus.CONFIRMED },
        skip: 5,
        take: 5,
        orderBy: [{ created_at: 'desc' }, { order_id: 'asc' }],
      });
      for (const status of Object.values(OrderStatus)) {
        expect(root.order.count).toHaveBeenCalledWith({
          where: { ...where, status },
        });
      }
      expect(result).toEqual({
        data: [summary],
        meta: {
          page: 2,
          limit: 5,
          total: 3,
          totalPages: 1,
          counts: { all: 17, ...perStatus },
        },
      });
    });

    it('UT-ORD-021: matches every order and totals every status without filters', async () => {
      const result = await overview.findOverview({ page: 1, limit: 10 });

      expect(root.order.findMany).toHaveBeenCalledWith(
        expect.objectContaining({ where: {}, skip: 0, take: 10 }),
      );
      expect(result.meta).toMatchObject({ total: 17, totalPages: 2 });
    });

    it('UT-ORD-022: bounds order_date on one side when only one date is given', async () => {
      await overview.findOverview({ page: 1, limit: 10, to: '2026-11-14' });

      expect(root.order.findMany).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { order_date: { lte: new Date('2026-11-14T00:00:00.000Z') } },
        }),
      );
    });

    it('UT-ORD-023: rejects a from date after the to date before querying', async () => {
      await expect(
        overview.findOverview({
          page: 1,
          limit: 10,
          from: '2026-11-14',
          to: '2026-11-01',
        }),
      ).rejects.toBeInstanceOf(BadRequestException);
      expect(root.$transaction).not.toHaveBeenCalled();
    });

    it('UT-ORD-024: rejects a page beyond the supported offset before querying', async () => {
      await expect(
        overview.findOverview({ page: 2_147_483_647, limit: 100 }),
      ).rejects.toBeInstanceOf(BadRequestException);
      expect(root.$transaction).not.toHaveBeenCalled();
    });

    it("UT-ORD-025: lists today's confirmed, unpaid orders oldest first", async () => {
      jest.useFakeTimers({ now: new Date('2026-11-30T17:00:00.000Z') });
      root.order.count.mockResolvedValue(1);

      try {
        const result = await overview.findUnpaidToday({
          page: 1,
          limit: 10,
        });

        expect(root.order.findMany).toHaveBeenCalledWith({
          where: {
            order_date: {
              gte: new Date('2026-12-01T00:00:00.000Z'),
              lte: new Date('2026-12-01T00:00:00.000Z'),
            },
            payment_status: PaymentStatus.UNPAID,
            status: {
              notIn: [
                OrderStatus.DRAFT,
                OrderStatus.CANCELLED,
                OrderStatus.VOIDED,
              ],
            },
          },
          skip: 0,
          take: 10,
          orderBy: [{ created_at: 'asc' }, { order_id: 'asc' }],
        });
        expect(result).toEqual({
          data: [summary],
          meta: { page: 1, limit: 10, total: 1, totalPages: 1 },
        });
      } finally {
        jest.useRealTimers();
      }
    });
  });
});
