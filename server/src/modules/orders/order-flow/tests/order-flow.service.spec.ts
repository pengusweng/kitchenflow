import {
  BadRequestException,
  ConflictException,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import {
  DiscountType,
  OrderChannel,
  PaymentMethod,
  Prisma,
} from '@prisma/client';
import { PrismaService } from '../../../../shared/prisma/prisma.service';
import { DiscountsService } from '../../../billing/discounts/discounts.service';
import { PaymentsService } from '../../../billing/payments/payments.service';
import { KitchenTicketService } from '../../../kitchen/kitchen-ticket/kitchen-ticket.service';
import { OrderItemsService } from '../../order-items/order-items.service';
import { OrdersService } from '../../orders/orders.service';
import { CreateOrderRequestDTO } from '../dto/create-order-request.dto';
import { OrderFlowService } from '../order-flow.service';

describe('OrderFlowService', () => {
  const orderId = 'order';
  const actorId = 'cashier';
  const tx = { name: 'tx' } as unknown as Prisma.TransactionClient;
  const ticket = { kitchen_ticket_id: 'ticket' };

  let calls: string[];
  let prisma: { $transaction: jest.Mock };
  let orders: Record<
    | 'create'
    | 'findOne'
    | 'setTotals'
    | 'confirm'
    | 'cancel'
    | 'cancelDraft'
    | 'assertCancellable'
    | 'voidOrder'
    | 'assertVoidable',
    jest.Mock
  >;
  let orderItems: { create: jest.Mock; subtotal: jest.Mock };
  let payments: {
    recordPayment: jest.Mock;
    recordPlatformPayment: jest.Mock;
    refund: jest.Mock;
  };
  let discounts: { apply: jest.Mock };
  let tickets: {
    createForOrder: jest.Mock;
    cancel: jest.Mock;
    void: jest.Mock;
    notifyChange: jest.Mock;
  };
  let service: OrderFlowService;

  function order(overrides: object = {}) {
    return {
      order_id: orderId,
      order_channel: OrderChannel.DINE_IN,
      kitchen_tickets_order: null,
      ...overrides,
    };
  }

  // Records the call order so tests can check what ran inside the transaction.
  function step<T>(name: string, value: T) {
    return jest.fn(() => {
      calls.push(name);
      return Promise.resolve(value);
    });
  }

  beforeEach(() => {
    jest.spyOn(Logger.prototype, 'warn').mockImplementation();
    calls = [];
    prisma = {
      $transaction: jest.fn(
        async (
          work: (client: Prisma.TransactionClient) => Promise<unknown>,
        ) => {
          calls.push('begin');
          const result = await work(tx);
          calls.push('commit');
          return result;
        },
      ),
    };
    orders = {
      create: step('orders.create', order()),
      findOne: step('orders.findOne', order()),
      setTotals: step('orders.setTotals', order()),
      confirm: step('orders.confirm', order()),
      cancel: step('orders.cancel', order({ status: 'CANCELLED' })),
      cancelDraft: step('orders.cancelDraft', order({ status: 'CANCELLED' })),
      assertCancellable: jest.fn(),
      voidOrder: step('orders.voidOrder', order({ status: 'VOIDED' })),
      assertVoidable: jest.fn(),
    };
    orderItems = {
      create: step('orderItems.create', [{ menu_item_id: 'burger' }]),
      subtotal: jest.fn().mockReturnValue(new Prisma.Decimal('378.00')),
    };
    payments = {
      recordPayment: step('payments.recordPayment', { payment_id: 'payment' }),
      recordPlatformPayment: step('payments.recordPlatformPayment', {}),
      refund: step('payments.refund', {
        payment_id: 'payment',
        refund_reason: 'Wrong order served.',
      }),
    };
    discounts = {
      apply: step('discounts.apply', { order_discount_id: 'discount' }),
    };
    tickets = {
      createForOrder: step('tickets.createForOrder', ticket),
      cancel: step('tickets.cancel', ticket),
      void: step('tickets.void', ticket),
      notifyChange: jest.fn(() => calls.push('notify')),
    };
    service = new OrderFlowService(
      prisma as unknown as PrismaService,
      orders as unknown as OrdersService,
      orderItems as unknown as OrderItemsService,
      payments as unknown as PaymentsService,
      discounts as unknown as DiscountsService,
      tickets as unknown as KitchenTicketService,
    );
  });

  afterEach(() => jest.restoreAllMocks());

  describe('create', () => {
    const dto: CreateOrderRequestDTO = {
      order_channel: OrderChannel.DINE_IN,
      table_reference: 'T1',
      lines: [{ menu_item_id: 'burger', quantity: 2 }],
    };

    it('UT-OFL-001: creates the draft, its lines and its totals in one transaction', async () => {
      await expect(service.create(actorId, dto)).resolves.toEqual(order());

      expect(orders.create).toHaveBeenCalledWith(
        actorId,
        { order_channel: OrderChannel.DINE_IN, table_reference: 'T1' },
        tx,
      );
      expect(orderItems.create).toHaveBeenCalledWith(
        orderId,
        OrderChannel.DINE_IN,
        dto.lines,
        tx,
      );
      expect(orders.setTotals).toHaveBeenCalledWith(
        orderId,
        {
          subtotal: new Prisma.Decimal('378.00'),
          total: new Prisma.Decimal('378.00'),
        },
        tx,
      );
      expect(calls).toEqual([
        'begin',
        'orders.create',
        'orderItems.create',
        'orders.setTotals',
        'orders.findOne',
        'commit',
      ]);
    });

    it('UT-OFL-002: saves no totals when a line is rejected', async () => {
      const error = new ConflictException('Menu item is not available');
      orderItems.create.mockRejectedValue(error);

      await expect(service.create(actorId, dto)).rejects.toBe(error);
      expect(orders.setTotals).not.toHaveBeenCalled();
      expect(calls).not.toContain('commit');
    });
  });

  describe('confirm', () => {
    it('UT-OFL-003: confirms a dine-in order and creates its ticket, then notifies the kitchen after commit', async () => {
      await service.confirm(orderId, actorId);

      expect(orders.confirm).toHaveBeenCalledWith(orderId, actorId, tx);
      expect(tickets.createForOrder).toHaveBeenCalledWith(order(), actorId, tx);
      expect(payments.recordPlatformPayment).not.toHaveBeenCalled();
      expect(calls).toEqual([
        'begin',
        'orders.confirm',
        'tickets.createForOrder',
        'orders.findOne',
        'commit',
        'notify',
      ]);
    });

    it.each([OrderChannel.GRABFOOD, OrderChannel.FOODPANDA])(
      'UT-OFL-004: records the platform payment of a %s order in the same transaction',
      async (order_channel) => {
        const platformOrder = order({ order_channel });
        orders.confirm.mockResolvedValue(platformOrder);

        await service.confirm(orderId, actorId);

        expect(payments.recordPlatformPayment).toHaveBeenCalledWith(
          platformOrder,
          actorId,
          tx,
        );
        expect(calls.indexOf('payments.recordPlatformPayment')).toBeLessThan(
          calls.indexOf('commit'),
        );
      },
    );

    it('UT-OFL-005: does not notify the kitchen when confirmation fails', async () => {
      const error = new ConflictException('Ticket numbers exhausted');
      tickets.createForOrder.mockRejectedValue(error);

      await expect(service.confirm(orderId, actorId)).rejects.toBe(error);
      expect(tickets.notifyChange).not.toHaveBeenCalled();
    });
  });

  describe('cancel', () => {
    it('UT-OFL-006: cancels a draft without a ticket on its own, ignoring any reason', async () => {
      await service.cancel(orderId, actorId, {
        cancellation_reason: 'Customer left.',
      });

      expect(orders.cancelDraft).toHaveBeenCalledWith(orderId, actorId, tx);
      expect(tickets.cancel).not.toHaveBeenCalled();
      expect(orders.cancel).not.toHaveBeenCalled();
    });

    it('UT-OFL-007: cancels an order with a ticket together with its ticket, then notifies the kitchen after commit', async () => {
      orders.findOne.mockImplementation(() => {
        calls.push('orders.findOne');
        return Promise.resolve(order({ kitchen_tickets_order: ticket }));
      });

      await service.cancel(orderId, actorId, {
        cancellation_reason: 'Customer left.',
      });

      expect(tickets.cancel).toHaveBeenCalledWith('ticket', tx);
      expect(orders.cancel).toHaveBeenCalledWith(
        orderId,
        actorId,
        'Customer left.',
        tx,
      );
      expect(calls).toEqual([
        'begin',
        'orders.findOne',
        'tickets.cancel',
        'orders.cancel',
        'commit',
        'notify',
      ]);
    });

    it('UT-OFL-008: rejects cancelling an order with a ticket without a reason as CANCELLATION_REASON_REQUIRED', async () => {
      orders.findOne.mockImplementation(() => {
        calls.push('orders.findOne');
        return Promise.resolve(order({ kitchen_tickets_order: ticket }));
      });
      const result = service.cancel(orderId, actorId, {});

      await expect(result).rejects.toMatchObject({
        status: 400,
        response: { code: 'CANCELLATION_REASON_REQUIRED' },
      });
      expect(tickets.cancel).not.toHaveBeenCalled();
      expect(orders.cancel).not.toHaveBeenCalled();
      expect(tickets.notifyChange).not.toHaveBeenCalled();
    });

    it('UT-OFL-011: rejects a finished order by its own state before touching its ticket', async () => {
      const completed = order({
        status: 'COMPLETED',
        kitchen_tickets_order: ticket,
      });
      orders.findOne.mockResolvedValue(completed);
      orders.assertCancellable.mockImplementation(() => {
        throw new ConflictException({ code: 'ORDER_ALREADY_COMPLETED' });
      });
      const result = service.cancel(orderId, actorId, {
        cancellation_reason: 'Customer left.',
      });

      await expect(result).rejects.toMatchObject({
        status: 409,
        response: { code: 'ORDER_ALREADY_COMPLETED' },
      });
      expect(orders.assertCancellable).toHaveBeenCalledWith(completed);
      expect(tickets.cancel).not.toHaveBeenCalled();
      expect(orders.cancel).not.toHaveBeenCalled();
      expect(orders.cancelDraft).not.toHaveBeenCalled();
      expect(tickets.notifyChange).not.toHaveBeenCalled();
    });
  });

  describe('void', () => {
    it('UT-OFL-015: voids a draft without a ticket on its own without notifying the kitchen', async () => {
      await expect(service.void(orderId, actorId)).resolves.toEqual(
        order({ status: 'VOIDED' }),
      );

      expect(orders.assertVoidable).toHaveBeenCalledWith(order());
      expect(tickets.void).not.toHaveBeenCalled();
      expect(orders.voidOrder).toHaveBeenCalledWith(orderId, actorId, tx);
      expect(tickets.notifyChange).not.toHaveBeenCalled();
      expect(calls).toEqual([
        'begin',
        'orders.findOne',
        'orders.voidOrder',
        'commit',
      ]);
    });

    it('UT-OFL-016: voids a confirmed order with a ticket together with its ticket, then notifies the kitchen after commit', async () => {
      orders.findOne.mockImplementation(() => {
        calls.push('orders.findOne');
        return Promise.resolve(order({ kitchen_tickets_order: ticket }));
      });

      await expect(service.void(orderId, actorId)).resolves.toEqual(
        order({ status: 'VOIDED' }),
      );

      expect(tickets.void).toHaveBeenCalledWith('ticket', tx);
      expect(orders.voidOrder).toHaveBeenCalledWith(orderId, actorId, tx);
      expect(calls).toEqual([
        'begin',
        'orders.findOne',
        'tickets.void',
        'orders.voidOrder',
        'commit',
        'notify',
      ]);
    });

    it('UT-OFL-017: rejects a platform or non-voidable order before touching its ticket or notifying the kitchen', async () => {
      const grabOrder = order({
        order_channel: OrderChannel.GRABFOOD,
        kitchen_tickets_order: ticket,
      });
      orders.findOne.mockResolvedValue(grabOrder);
      orders.assertVoidable.mockImplementation(() => {
        throw new BadRequestException({
          code: 'VOID_NOT_ALLOWED_FOR_PLATFORM',
        });
      });

      await expect(service.void(orderId, actorId)).rejects.toMatchObject({
        status: 400,
        response: { code: 'VOID_NOT_ALLOWED_FOR_PLATFORM' },
      });
      expect(orders.assertVoidable).toHaveBeenCalledWith(grabOrder);
      expect(tickets.void).not.toHaveBeenCalled();
      expect(orders.voidOrder).not.toHaveBeenCalled();
      expect(tickets.notifyChange).not.toHaveBeenCalled();
      expect(calls).not.toContain('commit');
    });

    it('UT-OFL-018: does not void the order or notify the kitchen when voiding its ticket fails', async () => {
      const error = new ConflictException({
        code: 'KITCHEN_TICKET_INVALID_STATUS',
      });
      orders.findOne.mockResolvedValue(
        order({ kitchen_tickets_order: ticket }),
      );
      tickets.void.mockRejectedValue(error);

      await expect(service.void(orderId, actorId)).rejects.toBe(error);
      expect(orders.voidOrder).not.toHaveBeenCalled();
      expect(tickets.notifyChange).not.toHaveBeenCalled();
      expect(calls).not.toContain('commit');
    });
  });

  describe('billing', () => {
    it('UT-OFL-009: records a cashier payment in its own transaction', async () => {
      const dto = {
        payment_method: PaymentMethod.CASH,
        amount_tendered: 500,
      };

      await expect(service.pay(orderId, actorId, dto)).resolves.toEqual({
        payment_id: 'payment',
      });
      expect(payments.recordPayment).toHaveBeenCalledWith(
        dto,
        orderId,
        actorId,
        tx,
      );
      expect(calls).toEqual(['begin', 'payments.recordPayment', 'commit']);
    });

    it('UT-OFL-010: applies a discount in its own transaction', async () => {
      const dto = {
        discount_type: DiscountType.PWD,
        id_number: 'PWD-0001',
        holder_name: 'Juan Dela Cruz',
      };

      await expect(
        service.applyDiscount(orderId, actorId, dto),
      ).resolves.toEqual({ order_discount_id: 'discount' });
      expect(discounts.apply).toHaveBeenCalledWith(dto, orderId, actorId, tx);
      expect(calls).toEqual(['begin', 'discounts.apply', 'commit']);
    });

    it('UT-OFL-012: validates the order exists and refunds its payment in one transaction', async () => {
      const dto = { refund_reason: 'Wrong order served.' };

      await expect(service.refund(orderId, actorId, dto)).resolves.toEqual({
        payment_id: 'payment',
        refund_reason: 'Wrong order served.',
      });
      expect(orders.findOne).toHaveBeenCalledWith(orderId, tx);
      expect(payments.refund).toHaveBeenCalledWith(orderId, actorId, dto, tx);
      expect(calls).toEqual([
        'begin',
        'orders.findOne',
        'payments.refund',
        'commit',
      ]);
    });

    it('UT-OFL-013: does not call payments.refund when the order does not exist', async () => {
      const error = new NotFoundException({ code: 'ORDER_NOT_FOUND' });
      orders.findOne.mockRejectedValue(error);

      await expect(
        service.refund(orderId, actorId, {
          refund_reason: 'Wrong order served.',
        }),
      ).rejects.toBe(error);
      expect(payments.refund).not.toHaveBeenCalled();
      expect(calls).not.toContain('commit');
    });

    it('UT-OFL-014: does not commit when payments.refund fails', async () => {
      const error = new ConflictException({ code: 'ORDER_ALREADY_REFUNDED' });
      payments.refund.mockRejectedValue(error);

      await expect(
        service.refund(orderId, actorId, {
          refund_reason: 'Wrong order served.',
        }),
      ).rejects.toBe(error);
      expect(orders.findOne).toHaveBeenCalledWith(orderId, tx);
      expect(calls).not.toContain('commit');
    });
  });
});
