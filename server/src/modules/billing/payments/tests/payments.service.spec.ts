import {
  BadRequestException,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';
import {
  Order,
  OrderChannel,
  OrderStatus,
  PaymentMethod,
  PaymentStatus,
  Prisma,
} from '@prisma/client';
import { OrdersService } from '../../../orders/orders/orders.service';
import { FindPaymentsDTO } from '../dto/find-payments.dto';
import { CreatePaymentDTO } from '../dto/payment.dto';
import { PaymentsRepository } from '../payments.repository';
import { PaymentsService } from '../payments.service';

describe('PaymentsService', () => {
  const orderId = 'order';
  const receivedById = 'cashier';
  const tx = {} as Prisma.TransactionClient;

  let paymentsRepository: {
    create: jest.Mock;
    findOne: jest.Mock;
    findAll: jest.Mock;
    refund: jest.Mock;
  };
  let ordersService: {
    findOne: jest.Mock;
    markPaid: jest.Mock;
    markRefunded: jest.Mock;
  };
  let service: PaymentsService;

  // Non-cash payments carry a reference by default, as the service requires.
  function payment(
    payment_method: PaymentMethod,
    amount_tendered: number,
  ): CreatePaymentDTO {
    if (payment_method === PaymentMethod.CASH) {
      return { payment_method, amount_tendered };
    }

    return { payment_method, amount_tendered, payment_reference: 'REF-1234' };
  }

  // A confirmed, unpaid dine-in order with a subtotal and total of 250 pesos.
  function order(overrides: object = {}) {
    return {
      order_id: orderId,
      status: OrderStatus.CONFIRMED,
      order_channel: OrderChannel.DINE_IN,
      payment_status: PaymentStatus.UNPAID,
      external_order_reference: null,
      subtotal: new Prisma.Decimal(250),
      total: new Prisma.Decimal(250),
      ...overrides,
    };
  }

  // Platform-settled payments only belong to GrabFood and Foodpanda orders.
  function orderPaidWith(method: PaymentMethod) {
    if (method === PaymentMethod.PLATFORM_SETTLED) {
      return order({ order_channel: OrderChannel.GRABFOOD });
    }

    return order();
  }

  function record(dto: CreatePaymentDTO) {
    return service.recordPayment(dto, orderId, receivedById, tx);
  }

  function savedAmount() {
    const [call] = paymentsRepository.create.mock.calls as [
      [unknown, Prisma.Decimal],
    ];
    const amount = call[1];
    return amount.toFixed(2);
  }

  function expectNothingWritten() {
    expect(paymentsRepository.create).not.toHaveBeenCalled();
    expect(ordersService.markPaid).not.toHaveBeenCalled();
  }

  beforeEach(() => {
    paymentsRepository = {
      create: jest.fn(
        (
          dto: CreatePaymentDTO,
          amount: Prisma.Decimal,
          order_id: string,
          received_by_id: string,
        ) =>
          Promise.resolve({
            payment_id: 'payment',
            ...dto,
            amount,
            order_id,
            received_by_id,
            received_by_name: 'Juan Dela Cruz',
          }),
      ),
      findOne: jest.fn(),
      findAll: jest
        .fn()
        .mockResolvedValue({ payments: [], total: 0, byMethod: [] }),
      refund: jest.fn(),
    };
    ordersService = {
      findOne: jest.fn().mockResolvedValue(order()),
      markPaid: jest.fn().mockResolvedValue({}),
      markRefunded: jest.fn().mockResolvedValue({}),
    };
    service = new PaymentsService(
      paymentsRepository as unknown as PaymentsRepository,
      ordersService as unknown as OrdersService,
    );
  });

  it('UT-PAY-001: rejects a payment for a missing order without writing', async () => {
    ordersService.findOne.mockRejectedValue(new NotFoundException());

    await expect(
      record(payment(PaymentMethod.CASH, 250)),
    ).rejects.toBeInstanceOf(NotFoundException);
    expectNothingWritten();
  });

  it('UT-PAY-002: records a GrabFood order platform payment for its total with the platform reference', async () => {
    const grabOrder = order({
      order_channel: OrderChannel.GRABFOOD,
      external_order_reference: 'GF-12345',
      total: new Prisma.Decimal('412.50'),
    });
    ordersService.findOne.mockResolvedValue(grabOrder);

    await service.recordPlatformPayment(
      grabOrder as unknown as Order,
      receivedById,
      tx,
    );

    expect(paymentsRepository.create).toHaveBeenCalledWith(
      {
        payment_method: PaymentMethod.PLATFORM_SETTLED,
        amount_tendered: 412.5,
        payment_reference: 'GF-12345',
      },
      expect.anything(),
      orderId,
      receivedById,
      tx,
    );
    expect(savedAmount()).toBe('412.50');
    expect(ordersService.markPaid).toHaveBeenCalledWith(orderId, tx);
  });

  it.each([250, 300])(
    'UT-PAY-003: accepts cash when %d pesos are tendered for a 250 peso total',
    async (tendered) => {
      const dto = payment(PaymentMethod.CASH, tendered);

      await expect(record(dto)).resolves.toMatchObject({
        order_id: orderId,
        received_by_id: receivedById,
        amount_tendered: tendered,
      });
      expect(ordersService.findOne).toHaveBeenCalledWith(orderId, tx);
      expect(paymentsRepository.create).toHaveBeenCalledWith(
        dto,
        expect.anything(),
        orderId,
        receivedById,
        tx,
      );
      expect(savedAmount()).toBe('250.00');
    },
  );

  it('UT-PAY-004: rejects short cash with INSUFFICIENT_AMOUNT_TENDERED without writing', async () => {
    const result = record(payment(PaymentMethod.CASH, 200));

    await expect(result).rejects.toBeInstanceOf(BadRequestException);
    await expect(result).rejects.toMatchObject({
      response: { code: 'INSUFFICIENT_AMOUNT_TENDERED' },
    });
    expectNothingWritten();
  });

  it.each([
    PaymentMethod.CARD,
    PaymentMethod.E_WALLET,
    PaymentMethod.PLATFORM_SETTLED,
  ])('UT-PAY-005: accepts an exact %s payment', async (method) => {
    ordersService.findOne.mockResolvedValue(orderPaidWith(method));
    const dto = payment(method, 250);

    await expect(record(dto)).resolves.toMatchObject({
      payment_method: method,
      amount_tendered: 250,
    });
    expect(paymentsRepository.create).toHaveBeenCalledWith(
      dto,
      expect.anything(),
      orderId,
      receivedById,
      tx,
    );
    expect(savedAmount()).toBe('250.00');
  });

  it.each([
    [PaymentMethod.CARD, 300],
    [PaymentMethod.CARD, 200],
    [PaymentMethod.E_WALLET, 300],
    [PaymentMethod.E_WALLET, 200],
    [PaymentMethod.PLATFORM_SETTLED, 300],
    [PaymentMethod.PLATFORM_SETTLED, 200],
  ])(
    'UT-PAY-006: rejects %s with %d pesos tendered for a 250 peso total as AMOUNT_TENDERED_MISMATCH',
    async (method, tendered) => {
      ordersService.findOne.mockResolvedValue(orderPaidWith(method));
      const result = record(payment(method, tendered));

      await expect(result).rejects.toBeInstanceOf(BadRequestException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'AMOUNT_TENDERED_MISMATCH' },
      });
      expectNothingWritten();
    },
  );

  it.each([
    [PaymentStatus.PAID, 'ORDER_ALREADY_PAID'],
    [PaymentStatus.REFUNDED, 'ORDER_ALREADY_REFUNDED'],
  ])(
    'UT-PAY-014: rejects a payment for a %s order as %s without writing',
    async (payment_status, code) => {
      ordersService.findOne.mockResolvedValue(order({ payment_status }));
      const result = record(payment(PaymentMethod.CASH, 250));

      await expect(result).rejects.toBeInstanceOf(ConflictException);
      await expect(result).rejects.toMatchObject({ response: { code } });
      expectNothingWritten();
    },
  );

  it.each([
    [PaymentMethod.CARD, undefined],
    [PaymentMethod.CARD, ''],
    [PaymentMethod.E_WALLET, undefined],
    [PaymentMethod.E_WALLET, ''],
    [PaymentMethod.PLATFORM_SETTLED, undefined],
    [PaymentMethod.PLATFORM_SETTLED, ''],
  ])(
    'UT-PAY-015: rejects %s with payment reference %p as PAYMENT_REFERENCE_REQUIRED without writing',
    async (method, payment_reference) => {
      ordersService.findOne.mockResolvedValue(orderPaidWith(method));
      const result = record({ ...payment(method, 250), payment_reference });

      await expect(result).rejects.toBeInstanceOf(BadRequestException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'PAYMENT_REFERENCE_REQUIRED' },
      });
      expectNothingWritten();
    },
  );

  it('UT-PAY-016: accepts cash without a payment reference', async () => {
    const dto = payment(PaymentMethod.CASH, 300);

    await expect(record(dto)).resolves.toMatchObject({
      payment_method: PaymentMethod.CASH,
    });
    expect(dto).not.toHaveProperty('payment_reference');
  });

  it("UT-PAY-017: saves the payment and marks the order PAID in the caller's transaction", async () => {
    await record(payment(PaymentMethod.CASH, 300));

    expect(paymentsRepository.create).toHaveBeenCalledWith(
      expect.anything(),
      expect.anything(),
      orderId,
      receivedById,
      tx,
    );
    expect(ordersService.markPaid).toHaveBeenCalledWith(orderId, tx);
  });

  it('UT-PAY-018: rejects a platform payment for an order without a platform reference', async () => {
    const grabOrder = order({ order_channel: OrderChannel.GRABFOOD });
    ordersService.findOne.mockResolvedValue(grabOrder);
    const result = service.recordPlatformPayment(
      grabOrder as unknown as Order,
      receivedById,
      tx,
    );

    await expect(result).rejects.toBeInstanceOf(BadRequestException);
    await expect(result).rejects.toMatchObject({
      response: { code: 'PAYMENT_REFERENCE_REQUIRED' },
    });
    expectNothingWritten();
  });

  it.each([
    [OrderStatus.DRAFT, 'ORDER_NOT_CONFIRMED'],
    [OrderStatus.CANCELLED, 'ORDER_CANCELLED'],
  ])(
    'UT-PAY-019: rejects a payment for a %s order as %s without writing',
    async (status, code) => {
      ordersService.findOne.mockResolvedValue(order({ status }));
      const result = record(payment(PaymentMethod.CASH, 250));

      await expect(result).rejects.toBeInstanceOf(ConflictException);
      await expect(result).rejects.toMatchObject({ response: { code } });
      expectNothingWritten();
    },
  );

  it.each([
    OrderStatus.CONFIRMED,
    OrderStatus.PREPARING,
    OrderStatus.COMPLETED,
  ])('UT-PAY-020: accepts a payment for a %s order', async (status) => {
    ordersService.findOne.mockResolvedValue(order({ status }));

    await expect(
      record(payment(PaymentMethod.CASH, 250)),
    ).resolves.toMatchObject({ order_id: orderId });
    expect(ordersService.markPaid).toHaveBeenCalledWith(orderId, tx);
  });

  it.each([
    [PaymentMethod.CASH, OrderChannel.GRABFOOD],
    [PaymentMethod.CARD, OrderChannel.FOODPANDA],
    [PaymentMethod.PLATFORM_SETTLED, OrderChannel.DINE_IN],
    [PaymentMethod.PLATFORM_SETTLED, OrderChannel.TAKEAWAY],
  ])(
    'UT-PAY-021: rejects a %s payment for a %s order as PAYMENT_METHOD_NOT_ALLOWED without writing',
    async (method, order_channel) => {
      ordersService.findOne.mockResolvedValue(order({ order_channel }));
      const result = record(payment(method, 250));

      await expect(result).rejects.toBeInstanceOf(BadRequestException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'PAYMENT_METHOD_NOT_ALLOWED' },
      });
      expectNothingWritten();
    },
  );

  it.each(['249.99', '250.01'])(
    'UT-PAY-022: records the order total of %s as the payment amount when 300 pesos cash is tendered',
    async (total) => {
      ordersService.findOne.mockResolvedValue(
        order({ total: new Prisma.Decimal(total) }),
      );

      await record(payment(PaymentMethod.CASH, 300));

      expect(savedAmount()).toBe(total);
    },
  );

  it('UT-PAY-023: charges the discounted total, not the subtotal', async () => {
    ordersService.findOne.mockResolvedValue(
      order({
        subtotal: new Prisma.Decimal('350.00'),
        total: new Prisma.Decimal('250.00'),
      }),
    );

    await record(payment(PaymentMethod.CASH, 250));

    expect(savedAmount()).toBe('250.00');
    expect(ordersService.markPaid).toHaveBeenCalledWith(orderId, tx);
  });

  describe('findOne', () => {
    const saved = {
      payment_id: 'payment',
      order_id: orderId,
      received_by_name: 'Juan Dela Cruz',
    };

    it.each([{ payment_id: 'payment' }, { order_id: orderId }])(
      'UT-PAY-007: finds a payment by %o',
      async (key) => {
        paymentsRepository.findOne.mockResolvedValue(saved);

        await expect(service.findOne(key)).resolves.toEqual(saved);
        expect(paymentsRepository.findOne).toHaveBeenCalledWith(key);
      },
    );

    it.each([{ payment_id: 'missing' }, { order_id: 'missing' }])(
      'UT-PAY-008: returns PAYMENT_NOT_FOUND when nothing matches %o',
      async (key) => {
        paymentsRepository.findOne.mockResolvedValue(null);
        const result = service.findOne(key);

        await expect(result).rejects.toBeInstanceOf(NotFoundException);
        await expect(result).rejects.toMatchObject({
          response: { code: 'PAYMENT_NOT_FOUND' },
        });
      },
    );
  });

  describe('findAll', () => {
    function query(overrides: Partial<FindPaymentsDTO> = {}) {
      return Object.assign(new FindPaymentsDTO(), overrides);
    }

    it('UT-PAY-009: returns the page with pagination metadata', async () => {
      const page = Array.from({ length: 5 }, (_, index) => ({
        payment_id: `payment-${index}`,
      }));
      paymentsRepository.findAll.mockResolvedValue({
        payments: page,
        total: 25,
        byMethod: [],
      });
      const dto = query({
        page: 2,
        limit: 10,
        payment_method: PaymentMethod.CASH,
      });

      await expect(service.findAll(dto)).resolves.toMatchObject({
        data: page,
        meta: { page: 2, limit: 10, total: 25, totalPages: 3 },
      });
      expect(paymentsRepository.findAll).toHaveBeenCalledWith(dto);
    });

    it('UT-PAY-010: returns an empty page when nothing matches', async () => {
      const result = await service.findAll(query());

      expect(result).toMatchObject({
        data: [],
        meta: { page: 1, limit: 10, total: 0, totalPages: 0 },
      });
      expect(result.meta.summary.amount.toFixed(2)).toBe('0.00');
      expect(result.meta.summary.by_method).toEqual([]);
    });

    it('UT-PAY-024: totals every matching payment by method, not just the page', async () => {
      const byMethod = [
        {
          payment_method: PaymentMethod.CARD,
          count: 2,
          amount: new Prisma.Decimal('1469.00'),
        },
        {
          payment_method: PaymentMethod.CASH,
          count: 9,
          amount: new Prisma.Decimal('6213.25'),
        },
      ];
      paymentsRepository.findAll.mockResolvedValue({
        payments: [{ payment_id: 'payment-0' }],
        total: 11,
        byMethod,
      });

      const { meta } = await service.findAll(query({ page: 1, limit: 1 }));

      expect(meta.summary.amount.toFixed(2)).toBe('7682.25');
      expect(meta.summary.by_method).toEqual(byMethod);
    });

    it('UT-PAY-011: rejects a from date after the to date without querying', async () => {
      const result = service.findAll(
        query({ from: '2026-11-27', to: '2026-11-01' }),
      );

      await expect(result).rejects.toBeInstanceOf(BadRequestException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'INVALID_DATE_RANGE' },
      });
      expect(paymentsRepository.findAll).not.toHaveBeenCalled();
    });

    it.each([
      { from: '2026-11-27', to: '2026-11-27' },
      { from: '2026-11-01', to: undefined },
      { from: undefined, to: '2026-11-27' },
    ])('UT-PAY-012: accepts from=$from and to=$to', async (range) => {
      const dto = query(range);

      await expect(service.findAll(dto)).resolves.toMatchObject({
        data: [],
      });
      expect(paymentsRepository.findAll).toHaveBeenCalledWith(dto);
    });

    it('UT-PAY-013: rejects a page beyond the supported offset without querying', async () => {
      const result = service.findAll(query({ page: 21_474_838, limit: 100 }));

      await expect(result).rejects.toBeInstanceOf(BadRequestException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'PAGINATION_UNSUPPORTED_RANGE' },
      });
      expect(paymentsRepository.findAll).not.toHaveBeenCalled();
    });
  });

  describe('refund', () => {
    const actorId = 'supervisor';
    const dto = { refund_reason: 'Wrong order served.' };
    const existingPayment = {
      payment_id: 'payment',
      order_id: orderId,
      refunded_at: null,
    };

    it("UT-PAY-028: refunds a paid payment and marks the order REFUNDED in the caller's transaction", async () => {
      const refundedPayment = {
        ...existingPayment,
        refunded_by_id: actorId,
        refund_reason: dto.refund_reason,
        refunded_at: new Date('2026-11-30T15:00:00.000Z'),
      };
      paymentsRepository.findOne.mockResolvedValue(existingPayment);
      paymentsRepository.refund.mockResolvedValue(refundedPayment);

      await expect(service.refund(orderId, actorId, dto, tx)).resolves.toEqual(
        refundedPayment,
      );
      expect(paymentsRepository.findOne).toHaveBeenCalledWith(
        { order_id: orderId },
        tx,
      );
      expect(paymentsRepository.refund).toHaveBeenCalledWith(
        orderId,
        existingPayment.payment_id,
        actorId,
        dto.refund_reason,
        tx,
      );
      expect(ordersService.markRefunded).toHaveBeenCalledWith(orderId, tx);
    });

    it('UT-PAY-029: rejects refunding an order with no payment as PAYMENT_NOT_FOUND without writing', async () => {
      paymentsRepository.findOne.mockResolvedValue(null);
      const result = service.refund(orderId, actorId, dto, tx);

      await expect(result).rejects.toBeInstanceOf(NotFoundException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'PAYMENT_NOT_FOUND' },
      });
      expect(paymentsRepository.refund).not.toHaveBeenCalled();
      expect(ordersService.markRefunded).not.toHaveBeenCalled();
    });

    it('UT-PAY-030: rejects refunding an already refunded payment as ORDER_ALREADY_REFUNDED without writing', async () => {
      paymentsRepository.findOne.mockResolvedValue({
        ...existingPayment,
        refunded_at: new Date('2026-11-30T14:00:00.000Z'),
      });
      const result = service.refund(orderId, actorId, dto, tx);

      await expect(result).rejects.toBeInstanceOf(ConflictException);
      await expect(result).rejects.toMatchObject({
        response: { code: 'ORDER_ALREADY_REFUNDED' },
      });
      expect(paymentsRepository.refund).not.toHaveBeenCalled();
      expect(ordersService.markRefunded).not.toHaveBeenCalled();
    });
  });
});
