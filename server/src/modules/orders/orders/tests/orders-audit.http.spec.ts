import { ConflictException, INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { UserRole } from '@prisma/client';
import {
  auditPipelineProviders,
  createAuditSpy,
} from '../../../../shared/testing/audit.testing';
import { AuthService } from '../../../auth/auth.service';
import { OrderFlowController } from '../../order-flow/order-flow.controller';
import { OrderFlowService } from '../../order-flow/order-flow.service';
import { AllOrdersController } from '../all-orders.controller';
import { OrdersController } from '../orders.controller';
import { OrdersService } from '../orders.service';

const actorId = '11111111-1111-4111-8111-111111111111';
const orderId = '33333333-3333-4333-8333-333333333333';
const discountId = '44444444-4444-4444-8444-444444444444';
const paymentId = '55555555-5555-4555-8555-555555555555';

// Order DTO validation is covered by orders.http.spec.ts; this spec only
// checks which audit rows each order action produces.
describe('Orders audit logging', () => {
  let app: INestApplication;
  let url: string;
  let role: UserRole;
  const audit = createAuditSpy();
  const orderFlow = {
    create: jest.fn(),
    confirm: jest.fn(),
    cancel: jest.fn(),
    pay: jest.fn(),
    applyDiscount: jest.fn(),
  };
  const orders = {
    findOverview: jest.fn(),
    findOne: jest.fn(),
  };
  const auth = {
    validateSession: jest.fn(() =>
      Promise.resolve({
        session_id: 'session',
        user_id: actorId,
        user: { user_id: actorId, role },
      }),
    ),
  };

  beforeAll(async () => {
    const module = await Test.createTestingModule({
      controllers: [OrderFlowController, OrdersController, AllOrdersController],
      providers: [
        { provide: OrderFlowService, useValue: orderFlow },
        { provide: OrdersService, useValue: orders },
        { provide: AuthService, useValue: auth },
        ...auditPipelineProviders(audit),
      ],
    }).compile();
    app = module.createNestApplication();
    app.useLogger(false);
    app.setGlobalPrefix('api');
    await app.listen(0);
    url = `${await app.getUrl()}/api/orders`;
  });

  afterAll(async () => app.close());

  beforeEach(() => {
    role = UserRole.CASHIER_STAFF;
    audit.create.mockClear().mockResolvedValue({});
    for (const mock of Object.values(orderFlow)) mock.mockReset();
    for (const mock of Object.values(orders)) mock.mockReset();
  });

  function call(method: string, path = '', body: unknown = {}) {
    return fetch(`${url}${path}`, {
      method,
      headers: {
        Authorization: 'Bearer token',
        'Content-Type': 'application/json',
      },
      body: method === 'GET' ? undefined : JSON.stringify(body),
    });
  }

  it('IT-ORD-040: Given a cashier and a supervisor, When an order is created, confirmed, discounted, paid and cancelled, Then audit each action against its record', async () => {
    orderFlow.create.mockResolvedValue({ order_id: orderId });
    orderFlow.confirm.mockResolvedValue({ order_id: orderId });
    orderFlow.applyDiscount.mockResolvedValue({
      order_discount_id: discountId,
    });
    orderFlow.pay.mockResolvedValue({ payment_id: paymentId });
    orderFlow.cancel.mockResolvedValue({ order_id: orderId });

    const statuses = [
      (await call('POST')).status,
      (await call('POST', `/${orderId}/confirm`)).status,
      (await call('POST', `/${orderId}/discount`)).status,
      (await call('POST', `/${orderId}/payment`)).status,
    ];
    role = UserRole.SUPERVISOR;
    statuses.push((await call('POST', `/${orderId}/cancel`)).status);

    expect(statuses).toEqual([201, 200, 201, 201, 200]);
    expect(audit.rows()).toEqual([
      expect.objectContaining({
        actor_id: actorId,
        action: 'ORDER_CREATED',
        entity_type: 'orders',
        entity_id: orderId,
        outcome: 'SUCCESS',
      }),
      expect.objectContaining({
        action: 'ORDER_CONFIRMED',
        entity_id: orderId,
        outcome: 'SUCCESS',
      }),
      expect.objectContaining({
        action: 'ORDER_DISCOUNT_APPLIED',
        entity_type: 'order_discounts',
        entity_id: discountId,
        outcome: 'SUCCESS',
      }),
      expect.objectContaining({
        action: 'PAYMENT_CREATED',
        entity_type: 'payments',
        entity_id: paymentId,
        outcome: 'SUCCESS',
      }),
      expect.objectContaining({
        action: 'ORDER_CANCELLED',
        entity_id: orderId,
        outcome: 'SUCCESS',
      }),
    ]);
  });

  it('IT-ORD-041: Given an order that is no longer a draft and one already paid, When they are confirmed and paid, Then audit FAILED rows with the conflict codes', async () => {
    orderFlow.confirm.mockRejectedValue(
      new ConflictException({ code: 'ORDER_NOT_CONFIRMABLE' }),
    );
    orderFlow.pay.mockRejectedValue(
      new ConflictException({ code: 'ORDER_ALREADY_PAID' }),
    );

    const confirmed = await call('POST', `/${orderId}/confirm`);
    const paid = await call('POST', `/${orderId}/payment`);

    expect([confirmed.status, paid.status]).toEqual([409, 409]);
    expect(audit.rows()).toEqual([
      expect.objectContaining({
        action: 'ORDER_CONFIRMED',
        entity_id: orderId,
        outcome: 'FAILED',
        reason: 'ORDER_NOT_CONFIRMABLE',
      }),
      expect.objectContaining({
        action: 'PAYMENT_CREATED',
        entity_id: null,
        outcome: 'FAILED',
        reason: 'ORDER_ALREADY_PAID',
      }),
    ]);
  });

  it('IT-ORD-042: Given kitchen staff and routine order reads, When orders are read and an order is created, Then only the role denial is audited', async () => {
    orders.findOverview.mockResolvedValue({ data: [], meta: {} });
    orders.findOne.mockResolvedValue({ order_id: orderId });

    const list = await call('GET');
    role = UserRole.KITCHEN_STAFF;
    const view = await call('GET', `/${orderId}`);
    const create = await call('POST');

    expect([list.status, view.status, create.status]).toEqual([200, 200, 403]);
    expect(orderFlow.create).not.toHaveBeenCalled();
    expect(audit.rows()).toEqual([
      expect.objectContaining({
        actor_id: actorId,
        action: 'ORDER_CREATED',
        outcome: 'DENIED',
        reason: 'ACCESS_DENIED',
      }),
    ]);
  });
});
