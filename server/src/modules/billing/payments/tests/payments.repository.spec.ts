import { DiscountType, Prisma } from '@prisma/client';
import { PrismaService } from '../../../../shared/prisma/prisma.service';
import { PaymentsRepository } from '../payments.repository';

describe('PaymentsRepository reads', () => {
  const discount = {
    discount_type: DiscountType.SENIOR_CITIZEN,
    holder_name: 'Juan Dela Cruz',
    vat_exempt_amount: new Prisma.Decimal('26.79'),
    discount_amount: new Prisma.Decimal('44.64'),
    applied_at: new Date('2026-11-27T04:10:00.000Z'),
  };

  // A saved payment as Prisma returns it with the receiver and order included.
  function saved(paymentId: string, orderDiscount: typeof discount | null) {
    return {
      payment_id: paymentId,
      order_id: `order-${paymentId}`,
      amount: new Prisma.Decimal('178.57'),
      received_by: { first_name: 'Maria', last_name: 'Clara' },
      order: {
        order_code: `ORD-${paymentId}`,
        order_channel: 'DINE_IN',
        discount_order: orderDiscount,
      },
    };
  }

  function setup() {
    const findUnique = jest.fn();
    const findMany = jest.fn();
    const count = jest.fn();
    const groupBy = jest.fn().mockResolvedValue([]);
    const update = jest.fn();
    const prisma = {
      payment: { findUnique, findMany, count, groupBy, update },
      $transaction: jest.fn((queries: Promise<unknown>[]) =>
        Promise.all(queries),
      ),
    };
    return {
      findUnique,
      findMany,
      count,
      update,
      repository: new PaymentsRepository(prisma as unknown as PrismaService),
    };
  }

  it.each([
    ['a discount', discount],
    ['no discount', null],
  ])(
    "UT-PAY-025: returns a payment whose order has %s with the receiver's name and the discount or null",
    async (_label, orderDiscount) => {
      const { findUnique, repository } = setup();
      findUnique.mockResolvedValue(saved('payment', orderDiscount));

      await expect(
        repository.findOne({ order_id: 'order-payment' }),
      ).resolves.toEqual({
        payment_id: 'payment',
        order_id: 'order-payment',
        amount: new Prisma.Decimal('178.57'),
        received_by_name: 'Maria Clara',
        order_code: 'ORD-payment',
        order_channel: 'DINE_IN',
        discount: orderDiscount,
      });
      expect(findUnique).toHaveBeenCalledWith({
        where: { order_id: 'order-payment' },
        include: {
          received_by: {
            select: { first_name: true, last_name: true },
          },
          order: {
            select: {
              order_code: true,
              order_channel: true,
              discount_order: {
                select: {
                  discount_type: true,
                  holder_name: true,
                  vat_exempt_amount: true,
                  discount_amount: true,
                  applied_at: true,
                },
              },
            },
          },
        },
      });
    },
  );

  it('UT-PAY-026: lists payments with each order discount or null, without the raw order or receiver', async () => {
    const { findMany, count, repository } = setup();
    findMany.mockResolvedValue([saved('a', discount), saved('b', null)]);
    count.mockResolvedValue(2);

    const { payments, total } = await repository.findAll({
      page: 1,
      limit: 10,
    });

    expect(total).toBe(2);
    expect(payments.map((payment) => payment.discount)).toEqual([
      discount,
      null,
    ]);
    for (const payment of payments) {
      expect(payment).not.toHaveProperty('order');
      expect(payment).not.toHaveProperty('received_by');
    }
  });

  it('UT-PAY-027: records a refund only while refunded_at and refunded_by_id are null', async () => {
    const { update, repository } = setup();
    const refunded = {
      payment_id: 'payment',
      order_id: 'order',
      refunded_by_id: 'supervisor',
      refund_reason: 'Wrong order served.',
      refunded_at: new Date('2026-11-30T15:00:00.000Z'),
    };
    update.mockResolvedValue(refunded);

    await expect(
      repository.refund(
        'order',
        'payment',
        'supervisor',
        'Wrong order served.',
      ),
    ).resolves.toEqual(refunded);
    expect(update).toHaveBeenCalledWith({
      where: {
        payment_id: 'payment',
        order_id: 'order',
        refunded_at: null,
        refunded_by_id: null,
      },
      data: {
        refunded_by_id: 'supervisor',
        refund_reason: 'Wrong order served.',
        refunded_at: expect.any(Date) as unknown,
      },
    });
  });
});
