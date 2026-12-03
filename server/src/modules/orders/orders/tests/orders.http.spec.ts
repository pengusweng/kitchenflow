import {
  INestApplication,
  ConflictException,
  NotFoundException,
  ValidationPipe,
} from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { OrderChannel, QcRejectionReason, UserRole } from '@prisma/client';
import { createHash, randomUUID } from 'node:crypto';
import { AppModule } from '../../../../app.module';
import { PrismaService } from '../../../../shared/prisma/prisma.service';
import { StorageService } from '../../../../shared/storage/storage.service';
import {
  cleanupCatalogFixture,
  createCatalogFixture,
  requireTestDatabase,
} from '../../../../shared/testing/catalog.fixture';
import { AuthService } from '../../../auth/auth.service';
import { PaymentsService } from '../../../billing/payments/payments.service';
import { KitchenTicketService } from '../../../kitchen/kitchen-ticket/kitchen-ticket.service';
import { OrderFlowController } from '../../order-flow/order-flow.controller';
import { OrderFlowService } from '../../order-flow/order-flow.service';
import { AllOrdersController } from '../all-orders.controller';
import { OrdersController } from '../orders.controller';
import { OrdersService } from '../orders.service';

type CreatedOrder = {
  order_id: string;
  order_code: string;
  order_number: number;
  external_order_reference: string | null;
};

describe('Orders HTTP endpoints (PostgreSQL integration)', () => {
  let app: INestApplication;
  let prisma: PrismaService;
  let fixture: Awaited<ReturnType<typeof createCatalogFixture>>;
  let tokens: string[];
  let url: string;
  const storage = {
    createDownloadUrl: jest.fn((key: string) =>
      Promise.resolve(`https://files.example.test/${key}`),
    ),
    putObject: jest.fn().mockResolvedValue(undefined),
  };

  beforeAll(async () => {
    requireTestDatabase();
    const module = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(StorageService)
      .useValue(storage)
      .compile();
    app = module.createNestApplication();
    app.useLogger(false);
    app.setGlobalPrefix('api');
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    prisma = app.get(PrismaService);
    await prisma.$connect();
    await app.listen(0, '127.0.0.1');
    url = `${await app.getUrl()}/api`;
  });

  beforeEach(async () => {
    if (!prisma) return;
    fixture = await createCatalogFixture(prisma);
    tokens = fixture.users.map(() => randomUUID());
    await prisma.userSession.createMany({
      data: fixture.users.map((user, index) => ({
        user_id: user.user_id,
        token_hash: createHash('sha256').update(tokens[index]).digest('hex'),
        expires_at: new Date(Date.now() + 3600000),
      })),
    });
    storage.putObject.mockClear();
  });

  afterEach(async () => {
    if (fixture) await cleanupCatalogFixture(prisma, fixture);
  });
  afterAll(async () => {
    await app?.close();
  });

  // Fixture users: 0 supervisor, 1 cashier, 2 superadmin, 3 supervisor,
  // 4 kitchen head, 5 kitchen staff. -1 sends no session.
  function request(
    path: string,
    method = 'GET',
    body?: unknown,
    user = 0,
    pin: string | null = fixture.pin,
  ) {
    return fetch(`${url}${path}`, {
      method,
      headers: {
        ...(user >= 0 ? { Authorization: `Bearer ${tokens[user]}` } : {}),
        ...(user >= 0 && user !== 1 && method !== 'GET' && pin !== null
          ? { 'X-Action-Pin': pin }
          : {}),
        ...(body === undefined || body instanceof FormData
          ? {}
          : { 'Content-Type': 'application/json' }),
      },
      body:
        body === undefined
          ? undefined
          : body instanceof FormData
            ? body
            : JSON.stringify(body),
    });
  }

  async function json(response: Response): Promise<Record<string, unknown>> {
    return (await response.json()) as Record<string, unknown>;
  }
  function channelBody(order_channel: OrderChannel = 'GRABFOOD') {
    return {
      menu_item_id: fixture.item.menu_item_id,
      order_channel,
      price: 120,
    };
  }
  async function channel(order_channel: OrderChannel = 'GRABFOOD') {
    return prisma.menuItemChannel.create({ data: channelBody(order_channel) });
  }
  function orderBody(order_channel: OrderChannel = 'TAKEAWAY') {
    return {
      order_channel,
      lines: [
        {
          menu_item_id: fixture.item.menu_item_id,
          quantity: 2,
          modifier_ids: [fixture.modifier.modifier_id],
        },
      ],
      ...(order_channel === 'DINE_IN' ? { table_reference: 'T1' } : {}),
      ...(['GRABFOOD', 'FOODPANDA'].includes(order_channel)
        ? {
            merchant_store_reference: 'test-store',
            external_order_reference: randomUUID(),
          }
        : {}),
    };
  }
  async function draft(order_channel: OrderChannel = 'TAKEAWAY') {
    const response = await request(
      '/orders',
      'POST',
      orderBody(order_channel),
      1,
    );
    expect(response.status).toBe(201);
    return (await response.json()) as CreatedOrder;
  }
  function confirm(orderId: string, user = 1) {
    return request(`/orders/${orderId}/confirm`, 'POST', undefined, user);
  }
  function cancel(orderId: string, body: unknown = {}, user = 0) {
    return request(`/orders/${orderId}/cancel`, 'POST', body, user);
  }
  // Pays a confirmed order's total in cash through order-flow, as a cashier.
  async function pay(orderId: string) {
    const { total } = await savedOrder(orderId);
    const response = await request(
      `/orders/${orderId}/payment`,
      'POST',
      { payment_method: 'CASH', amount_tendered: total.toNumber() },
      1,
    );
    expect(response.status).toBe(201);
  }
  async function savedOrder(orderId: string) {
    return prisma.order.findUniqueOrThrow({
      where: { order_id: orderId },
      include: {
        order_items_order: {
          include: { order_item_modifiers_order_item: true },
        },
        kitchen_tickets_order: true,
      },
    });
  }
  async function confirmedOrder() {
    const order = await draft();
    expect((await confirm(order.order_id)).status).toBe(200);
    return savedOrder(order.order_id);
  }
  // The day's order counter is shared by every order, so tests compare
  // against its value before they start.
  async function lastOrderNumber() {
    const counter = await prisma.orderDailyCounter.findFirst({
      orderBy: { order_date: 'desc' },
    });
    return counter?.last_number ?? 0;
  }
  function orderCode(orderNumber: number) {
    return `ORD-${String(orderNumber).padStart(5, '0')}`;
  }
  async function manilaToday() {
    const [{ order_date }] = await prisma.$queryRaw<
      { order_date: Date }[]
    >`SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Manila')::date AS order_date`;
    return order_date;
  }
  async function otherBrandItem() {
    const recipe = await prisma.recipe.create({
      data: {
        brand_id: fixture.otherBrand.brand_id,
        code: `mixed-recipe-${randomUUID()}`,
        name: 'Other brand recipe',
      },
    });
    return prisma.menuItem.create({
      data: {
        brand_id: fixture.otherBrand.brand_id,
        recipe_id: recipe.recipe_id,
        code: `mixed-menu-${randomUUID()}`,
        name: 'Other brand meal',
        img_url: 'uploads/fixture.png',
        base_price: 70,
      },
    });
  }

  it('IT-KT-014: Given a confirmed order, When kitchen staff claim its ticket, Then reads and assignee filters return the saved assignment', async () => {
    const order = await confirmedOrder();
    const ticketId = order.kitchen_tickets_order!.kitchen_ticket_id;
    const preparerId = fixture.users[5].user_id;
    const checkerId = fixture.users[4].user_id;
    const assignment = await request(
      `/kitchen-ticket/${ticketId}/preparer`,
      'PATCH',
      { preparer_id: preparerId },
      5,
    );
    expect(assignment.status).toBe(200);
    expect(await assignment.json()).toMatchObject({ preparer_id: preparerId });
    expect(
      (
        await request(
          `/kitchen-ticket/${ticketId}/checker`,
          'PATCH',
          { checker_id: checkerId },
          4,
        )
      ).status,
    ).toBe(200);
    expect(
      await (
        await request(`/kitchen-ticket/${ticketId}`, 'GET', undefined, 5)
      ).json(),
    ).toMatchObject({
      preparer_id: preparerId,
      checker_id: checkerId,
      status: 'QUEUED',
    });
    for (const path of [
      '/kitchen-ticket/today',
      `/kitchen-ticket/preparer/${preparerId}`,
      `/kitchen-ticket/checker/${checkerId}`,
    ]) {
      const response = await request(path, 'GET', undefined, 5);
      expect(response.status).toBe(200);
      expect(await response.json()).toEqual(
        expect.arrayContaining([
          expect.objectContaining({ kitchen_ticket_id: ticketId }),
        ]),
      );
    }
    const denied = await request(
      `/kitchen-ticket/${ticketId}/checker`,
      'PATCH',
      { checker_id: preparerId },
      5,
    );
    expect(denied.status).toBe(403);
    const duplicate = await request(
      `/kitchen-ticket/${ticketId}/preparer`,
      'PATCH',
      { preparer_id: checkerId },
      4,
    );
    expect(duplicate.status).toBe(409);
    expect(await duplicate.json()).toMatchObject({
      code: 'KITCHEN_TICKET_PREPARER_ALREADY_ASSIGNED',
    });
    expect(
      await prisma.kitchenTicket.findUniqueOrThrow({
        where: { kitchen_ticket_id: ticketId },
      }),
    ).toMatchObject({ preparer_id: preparerId, checker_id: checkerId });
  });

  it('IT-KT-015: Given a queued ticket, When two preparers race to claim it, Then exactly one assignment persists', async () => {
    const order = await confirmedOrder();
    const ticketId = order.kitchen_tickets_order!.kitchen_ticket_id;
    const responses = await Promise.all([
      request(
        `/kitchen-ticket/${ticketId}/preparer`,
        'PATCH',
        { preparer_id: fixture.users[4].user_id },
        4,
      ),
      request(
        `/kitchen-ticket/${ticketId}/preparer`,
        'PATCH',
        { preparer_id: fixture.users[5].user_id },
        5,
      ),
    ]);
    const statuses = [responses[0].status, responses[1].status];
    expect(statuses).toContain(200);
    // A loser can fail the service precheck (409) or the guarded Prisma write (404).
    const loser = statuses[0] === 200 ? statuses[1] : statuses[0];
    expect([404, 409]).toContain(loser);
    const winner = (await (
      statuses[0] === 200 ? responses[0] : responses[1]
    ).json()) as { preparer_id: string };
    expect(
      await prisma.kitchenTicket.findUniqueOrThrow({
        where: { kitchen_ticket_id: ticketId },
      }),
    ).toMatchObject({ preparer_id: winner.preparer_id });
  });

  it('IT-ORD-048: creates and confirms one mixed-brand order with one ticket', async () => {
    const otherItem = await otherBrandItem();
    const body = orderBody();
    body.lines.push({
      menu_item_id: otherItem.menu_item_id,
      quantity: 1,
      modifier_ids: [],
    });
    const created = await request('/orders', 'POST', body, 1);
    expect(created.status).toBe(201);
    const order = await json(created);
    expect(order.order_items_order).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          menu_item_id: fixture.item.menu_item_id,
          unit_price: '100',
          applied_recipe_id: fixture.recipe.recipe_id,
        }),
        expect.objectContaining({
          menu_item_id: otherItem.menu_item_id,
          unit_price: '70',
          applied_recipe_id: otherItem.recipe_id,
        }),
      ]),
    );
    // 2 × (100 + 25 extra rice) + 70
    expect(order.total).toBe('320');
    const orderId = order.order_id as string;

    expect((await confirm(orderId)).status).toBe(200);
    const again = await confirm(orderId);
    expect(again.status).toBe(409);
    expect(await json(again)).toMatchObject({ code: 'ORDER_NOT_CONFIRMABLE' });
    expect(
      await prisma.kitchenTicket.count({ where: { order_id: orderId } }),
    ).toBe(1);
  });

  it('IT-ORD-049: rejects an item from an inactive brand without creating an order', async () => {
    const otherItem = await otherBrandItem();
    await prisma.brand.update({
      where: { brand_id: fixture.otherBrand.brand_id },
      data: { is_active: false },
    });
    const body = orderBody();
    body.lines.push({
      menu_item_id: otherItem.menu_item_id,
      quantity: 1,
      modifier_ids: [],
    });
    const orders = await prisma.order.count();

    const response = await request('/orders', 'POST', body, 1);

    // Items of inactive brands are not looked up at all.
    expect(response.status).toBe(404);
    expect(await json(response)).toMatchObject({ code: 'MENU_ITEM_NOT_FOUND' });
    expect(await prisma.order.count()).toBe(orders);
  });

  it.each(['prepare', 'check', 'pass', 'reject', 'hand-over'] as const)(
    'IT-KFUL-023: rolls back fulfillment writes when %s fails after its first write and permits retry',
    async (operation) => {
      const order = await confirmedOrder();
      const ticketId = order.kitchen_tickets_order!.kitchen_ticket_id;
      const hasAttempt = operation === 'pass' || operation === 'reject';
      const status =
        operation === 'prepare'
          ? 'ACKNOWLEDGED'
          : operation === 'check'
            ? 'FOR_CHECKING'
            : operation === 'hand-over'
              ? 'READY'
              : 'CHECKING';
      await prisma.order.update({
        where: { order_id: order.order_id },
        data: { status: operation === 'prepare' ? 'CONFIRMED' : 'PREPARING' },
      });
      await prisma.kitchenTicket.update({
        where: { kitchen_ticket_id: ticketId },
        data: {
          status,
          preparer_id: fixture.users[5].user_id,
          checker_id: fixture.users[4].user_id,
        },
      });
      const attempt = hasAttempt
        ? await prisma.kitchenTicketQcAttempt.create({
            data: {
              kitchen_ticket_id: ticketId,
              checker_id: fixture.users[4].user_id,
              attempt_number: 1,
              status: 'IN_PROGRESS',
            },
          })
        : null;
      const path = hasAttempt
        ? `/kitchen-fulfillment/qc-attempts/${attempt!.qc_attempt_id}/${operation}`
        : `/kitchen-fulfillment/${ticketId}/${operation}`;
      const body =
        operation === 'reject'
          ? {
              rejections: [
                {
                  order_item_id: order.order_items_order[0].order_item_id,
                  portion_number: 1,
                  rejection_reason: QcRejectionReason.INCOMPLETE,
                  description: 'Needs another portion',
                },
              ],
            }
          : undefined;
      const actor =
        operation === 'prepare' || operation === 'hand-over' ? 5 : 4;
      const before = await savedOrder(order.order_id);
      const history = () =>
        prisma.kitchenTicketQcAttempt.findMany({
          where: { kitchen_ticket_id: ticketId },
          include: { rejections: true },
        });
      const beforeHistory = await history();
      const error = new Error(
        'Injected failure after the first transactional write',
      );
      const tickets = app.get(KitchenTicketService);
      // The preceding service call performs a real write in this transaction.
      const failure =
        operation === 'prepare'
          ? jest
              .spyOn(app.get(OrdersService), 'prepare')
              .mockRejectedValueOnce(error)
          : operation === 'check'
            ? jest.spyOn(tickets, 'check').mockRejectedValueOnce(error)
            : operation === 'pass'
              ? jest.spyOn(tickets, 'ready').mockRejectedValueOnce(error)
              : operation === 'reject'
                ? jest.spyOn(tickets, 'rework').mockRejectedValueOnce(error)
                : jest.spyOn(tickets, 'handOver').mockRejectedValueOnce(error);
      try {
        expect((await request(path, 'POST', body, actor)).status).toBe(500);
        expect(failure).toHaveBeenCalledTimes(1);
      } finally {
        failure.mockRestore();
      }
      expect(await savedOrder(order.order_id)).toEqual(before);
      expect(await history()).toEqual(beforeHistory);
      expect(
        await prisma.handoff.count({ where: { kitchen_ticket_id: ticketId } }),
      ).toBe(0);
      expect((await request(path, 'POST', body, actor)).status).toBe(200);
      const expected = {
        prepare: 'PREPARING',
        check: 'CHECKING',
        pass: 'READY',
        reject: 'REWORKING',
        'hand-over': 'HANDED_OVER',
      }[operation];
      expect(
        (await savedOrder(order.order_id)).kitchen_tickets_order!.status,
      ).toBe(expected);
    },
  );

  it('IT-KFUL-015: completes preparation rejection rework QC approval and image-free handover through authenticated endpoints', async () => {
    const order = await confirmedOrder();
    const ticketId = order.kitchen_tickets_order!.kitchen_ticket_id;
    const ticketPath = `/kitchen-fulfillment/${ticketId}`;
    const preparerId = fixture.users[5].user_id;
    const checkerId = fixture.users[4].user_id;
    expect(
      (
        await request(
          `/kitchen-ticket/${ticketId}/preparer`,
          'PATCH',
          { preparer_id: preparerId },
          5,
        )
      ).status,
    ).toBe(200);
    expect(
      (
        await request(
          `/kitchen-ticket/${ticketId}/checker`,
          'PATCH',
          { checker_id: checkerId },
          4,
        )
      ).status,
    ).toBe(200);

    const acknowledged = await request(
      `${ticketPath}/acknowledge`,
      'POST',
      undefined,
      5,
    );
    expect(acknowledged.status).toBe(200);
    expect(await json(acknowledged)).toMatchObject({ status: 'ACKNOWLEDGED' });
    const prepared = await request(
      `${ticketPath}/prepare`,
      'POST',
      undefined,
      5,
    );
    expect(prepared.status).toBe(200);
    expect(await json(prepared)).toMatchObject({
      ticket: { status: 'PREPARING' },
      order: { status: 'PREPARING' },
    });
    expect(
      (await request(`${ticketPath}/for-checking`, 'POST', undefined, 5))
        .status,
    ).toBe(200);

    const checked = await request(`${ticketPath}/check`, 'POST', undefined, 4);
    expect(checked.status).toBe(200);
    const first = (await checked.json()) as {
      ticket: { status: string };
      attempt: {
        qc_attempt_id: string;
        attempt_number: number;
        status: string;
      };
    };
    expect(first).toMatchObject({
      ticket: { status: 'CHECKING' },
      attempt: { status: 'IN_PROGRESS', attempt_number: 1 },
    });
    const rejected = await request(
      `/kitchen-fulfillment/qc-attempts/${first.attempt.qc_attempt_id}/reject`,
      'POST',
      {
        rejections: [
          {
            order_item_id: order.order_items_order[0].order_item_id,
            portion_number: 1,
            rejection_reason: Object.values(QcRejectionReason)[0],
            description: 'Portion needs rework.',
          },
        ],
      },
      4,
    );
    expect(rejected.status).toBe(200);
    expect(await json(rejected)).toMatchObject({
      ticket: { status: 'REWORKING', preparer_id: preparerId },
      attempt: { status: 'FAILED' },
      rejections: [{ portion_number: 1 }],
    });

    expect(
      (await request(`${ticketPath}/for-checking`, 'POST', undefined, 5))
        .status,
    ).toBe(200);
    const rechecked = await request(
      `${ticketPath}/check`,
      'POST',
      undefined,
      4,
    );
    expect(rechecked.status).toBe(200);
    const second = (await rechecked.json()) as {
      attempt: { qc_attempt_id: string; attempt_number: number };
    };
    expect(second.attempt.attempt_number).toBe(2);
    const passed = await request(
      `/kitchen-fulfillment/qc-attempts/${second.attempt.qc_attempt_id}/pass`,
      'POST',
      undefined,
      4,
    );
    expect(passed.status).toBe(200);
    expect(await json(passed)).toMatchObject({
      ticket: { status: 'READY' },
      attempt: { status: 'PASSED' },
    });

    const handedOver = await request(
      `${ticketPath}/hand-over`,
      'POST',
      undefined,
      5,
    );
    expect(handedOver.status).toBe(200);
    expect(await json(handedOver)).toMatchObject({
      order: {
        status: 'COMPLETED',
        kitchen_tickets_order: { status: 'HANDED_OVER' },
      },
      handedOverTicket: { status: 'HANDED_OVER' },
    });
    const saved = await savedOrder(order.order_id);
    expect(saved.status).toBe('COMPLETED');
    expect(saved.kitchen_tickets_order?.status).toBe('HANDED_OVER');
    expect(
      await prisma.kitchenTicketQcAttempt.count({
        where: { kitchen_ticket_id: ticketId },
      }),
    ).toBe(2);
  });

  it.each([
    ['CONFIRMED', 'QUEUED'],
    ['CONFIRMED', 'ACKNOWLEDGED'],
    ['PREPARING', 'PREPARING'],
    ['PREPARING', 'FOR_CHECKING'],
    ['PREPARING', 'CHECKING'],
    ['PREPARING', 'REWORKING'],
    ['PREPARING', 'READY'],
  ] as const)(
    'IT-KFUL-001: cancels a %s order and its %s ticket together and rejects a second cancellation',
    async (orderStatus, ticketStatus) => {
      const original = await confirmedOrder();
      await prisma.order.update({
        where: { order_id: original.order_id },
        data: { status: orderStatus },
      });
      await prisma.kitchenTicket.update({
        where: { order_id: original.order_id },
        data: { status: ticketStatus },
      });

      const response = await cancel(original.order_id, {
        cancellation_reason: '  Customer request  ',
      });

      expect(response.status).toBe(200);
      expect(await json(response)).toMatchObject({
        status: 'CANCELLED',
        cancelled_by_id: fixture.users[0].user_id,
        cancellation_reason: 'Customer request',
        kitchen_tickets_order: { status: 'CANCELLED' },
      });
      const saved = await savedOrder(original.order_id);
      expect(saved.cancelled_at).toBeInstanceOf(Date);
      expect(saved.kitchen_tickets_order?.cancelled_at).toBeInstanceOf(Date);

      const retry = await cancel(original.order_id, {
        cancellation_reason: 'Different reason',
      });
      expect(retry.status).toBe(409);
      expect(await json(retry)).toMatchObject({
        code: 'ORDER_ALREADY_CANCELLED',
      });
      expect(await savedOrder(original.order_id)).toEqual(saved);
    },
  );

  it.each([
    {
      name: 'a ticketed order without a reason',
      orderStatus: 'CONFIRMED',
      ticketStatus: 'QUEUED',
      body: {},
      status: 400,
      code: 'CANCELLATION_REASON_REQUIRED',
    },
    {
      name: 'a handed-over ticket',
      orderStatus: 'PREPARING',
      ticketStatus: 'HANDED_OVER',
      body: { cancellation_reason: 'Customer request' },
      status: 409,
      code: 'KITCHEN_TICKET_INVALID_STATUS',
    },
    {
      name: 'a completed order',
      orderStatus: 'COMPLETED',
      ticketStatus: 'HANDED_OVER',
      body: { cancellation_reason: 'Customer request' },
      status: 409,
      code: 'ORDER_ALREADY_COMPLETED',
    },
  ] as const)(
    'IT-KFUL-002: rejects cancelling $name as $code without changing either record',
    async ({ orderStatus, ticketStatus, body, status, code }) => {
      const original = await confirmedOrder();
      await prisma.order.update({
        where: { order_id: original.order_id },
        data: { status: orderStatus },
      });
      await prisma.kitchenTicket.update({
        where: { order_id: original.order_id },
        data: { status: ticketStatus },
      });
      const before = await savedOrder(original.order_id);

      const response = await cancel(original.order_id, body);
      expect(response.status).toBe(status);
      expect(await json(response)).toMatchObject({ code });
      expect(await savedOrder(original.order_id)).toEqual(before);
    },
  );

  it('IT-KFUL-003: rolls back ticket cancellation when order cancellation fails and safely retries', async () => {
    const original = await confirmedOrder();
    const body = { cancellation_reason: 'Customer request' };
    const failure = jest
      .spyOn(app.get(OrdersService), 'cancel')
      .mockRejectedValueOnce(
        new ConflictException('Injected order cancellation failure'),
      );
    try {
      expect((await cancel(original.order_id, body)).status).toBe(409);
      expect(await savedOrder(original.order_id)).toEqual(original);
    } finally {
      failure.mockRestore();
    }

    expect((await cancel(original.order_id, body)).status).toBe(200);
    expect(
      (await savedOrder(original.order_id)).kitchen_tickets_order?.status,
    ).toBe('CANCELLED');
  });

  it('IT-KFUL-004: cancels a draft on its own and rejects a second cancellation', async () => {
    const order = await draft();

    const cancelled = await cancel(order.order_id);
    expect(cancelled.status).toBe(200);
    expect(await json(cancelled)).toMatchObject({
      status: 'CANCELLED',
      cancelled_by_id: fixture.users[0].user_id,
      kitchen_tickets_order: null,
    });
    const saved = await savedOrder(order.order_id);

    const retry = await cancel(order.order_id);
    expect(retry.status).toBe(409);
    expect(await json(retry)).toMatchObject({
      code: 'ORDER_ALREADY_CANCELLED',
    });
    expect(await savedOrder(order.order_id)).toEqual(saved);
  });

  it.each([
    { name: 'a client-supplied order ID', change: { order_id: randomUUID() } },
    { name: 'empty lines', change: { lines: [] } },
    {
      name: 'too many lines',
      change: {
        lines: Array.from({ length: 101 }, () => ({
          menu_item_id: randomUUID(),
          quantity: 1,
        })),
      },
    },
    { name: 'unknown field', change: { unexpected: true } },
    { name: 'client-supplied code', change: { order_code: 'ORD-00001' } },
    ...[0, -1, 1.5, 10000].map((quantity) => ({
      name: `quantity ${quantity}`,
      change: { lines: [{ menu_item_id: randomUUID(), quantity }] },
    })),
    {
      name: 'duplicate modifiers',
      change: {
        lines: [
          {
            menu_item_id: randomUUID(),
            quantity: 1,
            modifier_ids: [fixtureId(), fixtureId()],
          },
        ],
      },
    },
    {
      name: 'too many modifiers',
      change: {
        lines: [
          {
            menu_item_id: randomUUID(),
            quantity: 1,
            modifier_ids: Array.from({ length: 101 }, () => randomUUID()),
          },
        ],
      },
    },
  ])(
    'IT-ORD-001 Given $name When posting an order Then reject without persistence',
    async ({ change }) => {
      const orders = await prisma.order.count();
      const lastNumber = await lastOrderNumber();

      expect(
        (await request('/orders', 'POST', { ...orderBody(), ...change }, 1))
          .status,
      ).toBe(400);
      expect(await prisma.order.count()).toBe(orders);
      expect(await lastOrderNumber()).toBe(lastNumber);
    },
  );

  // A constant valid UUID deliberately repeated by the duplicate-modifier case.
  function fixtureId() {
    return '00000000-0000-4000-8000-000000000001';
  }

  it.each(['confirm', 'cancel', 'payment', 'discount'])(
    'IT-ORD-002 Given an invalid order UUID When calling %s Then reject without changing the draft',
    async (operation) => {
      const order = await draft();
      const before = await savedOrder(order.order_id);
      expect(
        (await request(`/orders/invalid/${operation}`, 'POST', {}, 0)).status,
      ).toBe(400);
      expect(await savedOrder(order.order_id)).toEqual(before);
    },
  );

  it('IT-ORD-055: Given an old client still sending payment_status PAID When confirming a takeaway order Then the order stays UNPAID with no payment', async () => {
    const order = await draft();
    const response = await request(
      `/orders/${order.order_id}/confirm`,
      'POST',
      { payment_status: 'PAID' },
      1,
    );

    expect(response.status).toBe(200);
    expect(await json(response)).toMatchObject({
      status: 'CONFIRMED',
      payment_status: 'UNPAID',
    });
    expect(
      await prisma.payment.count({ where: { order_id: order.order_id } }),
    ).toBe(0);
  });

  it.each(['GRABFOOD', 'FOODPANDA'] as const)(
    'IT-ORD-056: Given a %s draft When confirming Then save a PLATFORM_SETTLED payment for the total and mark the order PAID',
    async (order_channel) => {
      await channel(order_channel);
      const order = await draft(order_channel);
      const response = await confirm(order.order_id);

      expect(response.status).toBe(200);
      // 2 × (120 channel price + 25 extra rice)
      expect(await json(response)).toMatchObject({
        payment_status: 'PAID',
        total: '290',
      });
      const payment = await prisma.payment.findUniqueOrThrow({
        where: { order_id: order.order_id },
      });
      expect(payment).toMatchObject({
        payment_method: 'PLATFORM_SETTLED',
        payment_reference: order.external_order_reference,
        received_by_id: fixture.users[1].user_id,
      });
      expect(payment.amount.toFixed(2)).toBe('290.00');
      expect(payment.amount_tendered.toFixed(2)).toBe('290.00');
    },
  );

  it('IT-PAY-015: rolls back a cashier payment when marking the order paid fails and accepts a retry', async () => {
    const order = await confirmedOrder();
    const paymentPath = `/orders/${order.order_id}/payment`;
    const body = {
      payment_method: 'CASH',
      amount_tendered: order.total.toNumber() + 50,
    };
    const orders = app.get(OrdersService);
    const failure = jest
      .spyOn(orders, 'markPaid')
      .mockImplementationOnce(async (orderId, tx) => {
        await OrdersService.prototype.markPaid.call(orders, orderId, tx);
        throw new Error('Injected failure after marking the order paid');
      });

    try {
      expect((await request(paymentPath, 'POST', body, 1)).status).toBe(500);
      expect(failure).toHaveBeenCalledTimes(1);
    } finally {
      failure.mockRestore();
    }
    expect(await savedOrder(order.order_id)).toMatchObject({
      status: 'CONFIRMED',
      payment_status: 'UNPAID',
      kitchen_tickets_order: order.kitchen_tickets_order,
    });
    const where = { order_id: order.order_id };
    expect(await prisma.payment.count({ where })).toBe(0);

    const retry = await request(paymentPath, 'POST', body, 1);
    expect(retry.status).toBe(201);
    const payment = await prisma.payment.findUniqueOrThrow({ where });
    expect(await json(retry)).toMatchObject({ payment_id: payment.payment_id });
    expect(payment).toMatchObject({
      payment_method: 'CASH',
      received_by_id: fixture.users[1].user_id,
    });
    expect(payment.amount.equals(order.total)).toBe(true);
    expect(payment.amount_tendered.minus(payment.amount).toFixed(2)).toBe(
      '50.00',
    );
    expect((await savedOrder(order.order_id)).payment_status).toBe('PAID');
  });

  it('IT-PAY-016: lets the cashier settle a preparing order while the same kitchen ticket continues through fulfillment', async () => {
    const order = await confirmedOrder();
    const ticketId = order.kitchen_tickets_order!.kitchen_ticket_id;
    const ticketPath = `/kitchen-fulfillment/${ticketId}`;
    const advance = (action: string) =>
      request(`${ticketPath}/${action}`, 'POST', undefined, 5);
    const assigned = await request(
      `/kitchen-ticket/${ticketId}/preparer`,
      'PATCH',
      { preparer_id: fixture.users[5].user_id },
      5,
    );
    expect(assigned.status).toBe(200);
    expect((await advance('acknowledge')).status).toBe(200);
    expect((await advance('prepare')).status).toBe(200);
    const beforePayment = await savedOrder(order.order_id);
    expect(beforePayment.kitchen_tickets_order?.status).toBe('PREPARING');

    const unpaidPath = `/orders/unpaid/today?search=${encodeURIComponent(order.order_code)}`;
    const unpaid = await request(unpaidPath, 'GET', undefined, 1);
    expect(unpaid.status).toBe(200);
    expect(await json(unpaid)).toMatchObject({
      data: [
        {
          order_id: order.order_id,
          status: 'PREPARING',
          payment_status: 'UNPAID',
        },
      ],
    });

    const paymentPath = `/orders/${order.order_id}/payment`;
    const body = {
      payment_method: 'CARD',
      amount_tendered: order.total.toNumber(),
      payment_reference: 'CARD-AUTH-123',
    };
    expect((await request(paymentPath, 'POST', body, 5)).status).toBe(403);
    const paid = await request(paymentPath, 'POST', body, 1);
    expect(paid.status).toBe(201);
    expect(await savedOrder(order.order_id)).toMatchObject({
      status: 'PREPARING',
      payment_status: 'PAID',
      kitchen_tickets_order: beforePayment.kitchen_tickets_order,
    });
    const after = await request(unpaidPath, 'GET', undefined, 1);
    expect(after.status).toBe(200);
    expect(await json(after)).toMatchObject({ data: [], meta: { total: 0 } });

    const duplicate = await request(paymentPath, 'POST', body, 1);
    expect(duplicate.status).toBe(409);
    expect(await json(duplicate)).toMatchObject({ code: 'ORDER_ALREADY_PAID' });
    const payment = await prisma.payment.findUniqueOrThrow({
      where: { order_id: order.order_id },
    });
    expect(payment).toMatchObject({
      payment_method: 'CARD',
      payment_reference: 'CARD-AUTH-123',
      received_by_id: fixture.users[1].user_id,
    });

    const forChecking = await advance('for-checking');
    expect(forChecking.status).toBe(200);
    expect(await savedOrder(order.order_id)).toMatchObject({
      status: 'PREPARING',
      payment_status: 'PAID',
      kitchen_tickets_order: {
        kitchen_ticket_id: ticketId,
        status: 'FOR_CHECKING',
      },
    });
  });

  it('IT-DSC-001: Given a confirmed takeaway order When a cashier applies a senior discount and pays Then the payment is for the discounted total', async () => {
    const order = await draft();
    const discountPath = `/orders/${order.order_id}/discount`;
    expect((await confirm(order.order_id)).status).toBe(200);

    const applied = await request(
      discountPath,
      'POST',
      {
        discount_type: 'SENIOR_CITIZEN',
        id_number: '  OSCA-2026-001234 ',
        holder_name: ' Juan Dela Cruz ',
      },
      1,
    );
    expect(applied.status).toBe(201);
    // 2 × (100 + 25) = 250; 250 ÷ 1.12 = 223.21; 20% of that is 44.64.
    const body = await json(applied);
    expect(body).toMatchObject({
      order_id: order.order_id,
      applied_by_id: fixture.users[1].user_id,
      discount_type: 'SENIOR_CITIZEN',
      id_number: 'OSCA-2026-001234',
      holder_name: 'Juan Dela Cruz',
    });
    expect(Number(body.vat_exempt_amount)).toBe(26.79);
    expect(Number(body.discount_amount)).toBe(44.64);
    expect(Number(body.total)).toBe(178.57);

    const read = await json(
      await request(`/orders/${order.order_id}`, 'GET', undefined, 1),
    );
    expect(Number(read.subtotal)).toBe(250);
    expect(Number(read.total)).toBe(178.57);
    expect(read.discount_order).toMatchObject({
      order_discount_id: body.order_discount_id,
    });

    const payWith = (amount_tendered: number) =>
      request(
        `/orders/${order.order_id}/payment`,
        'POST',
        { payment_method: 'CASH', amount_tendered },
        1,
      );
    const short = await payWith(150);
    expect(short.status).toBe(400);
    expect(await json(short)).toMatchObject({
      code: 'INSUFFICIENT_AMOUNT_TENDERED',
    });
    expect((await payWith(200)).status).toBe(201);
    const payment = await prisma.payment.findUniqueOrThrow({
      where: { order_id: order.order_id },
    });
    expect(payment.amount.toFixed(2)).toBe('178.57');
    expect(payment.amount_tendered.toFixed(2)).toBe('200.00');
    expect((await savedOrder(order.order_id)).payment_status).toBe('PAID');

    const late = await request(
      discountPath,
      'POST',
      {
        discount_type: 'PWD',
        id_number: 'PWD-1',
        holder_name: 'Maria Clara',
      },
      1,
    );
    expect(late.status).toBe(409);
    expect(await json(late)).toMatchObject({ code: 'ORDER_ALREADY_PAID' });
    expect(
      await prisma.orderDiscount.count({ where: { order_id: order.order_id } }),
    ).toBe(1);
  });

  it('IT-DSC-002: Given invalid discount requests When applying a discount Then reject each one without saving a discount', async () => {
    const valid = {
      discount_type: 'PWD',
      id_number: 'PWD-2026-000001',
      holder_name: 'Maria Clara',
    };
    const apply = (orderId: string, body: unknown, user = 1) =>
      request(`/orders/${orderId}/discount`, 'POST', body, user);

    const unconfirmed = await draft();
    const confirmed = await draft();
    expect((await confirm(confirmed.order_id)).status).toBe(200);
    await channel('GRABFOOD');
    const platform = await draft('GRABFOOD');
    expect((await confirm(platform.order_id)).status).toBe(200);

    for (const body of [
      { ...valid, discount_type: 'STUDENT' },
      { ...valid, id_number: '   ' },
      { ...valid, holder_name: '' },
      { ...valid, unexpected: true },
    ]) {
      expect((await apply(confirmed.order_id, body)).status).toBe(400);
    }
    expect((await apply('not-a-uuid', valid)).status).toBe(400);
    expect((await apply(confirmed.order_id, valid, 5)).status).toBe(403);

    const draftResponse = await apply(unconfirmed.order_id, valid);
    expect(draftResponse.status).toBe(409);
    expect(await json(draftResponse)).toMatchObject({
      code: 'ORDER_NOT_CONFIRMED',
    });

    const platformResponse = await apply(platform.order_id, valid);
    expect(platformResponse.status).toBe(400);
    expect(await json(platformResponse)).toMatchObject({
      code: 'DISCOUNT_NOT_ALLOWED_FOR_PLATFORM',
    });

    expect(
      await prisma.orderDiscount.count({
        where: {
          order_id: {
            in: [unconfirmed.order_id, confirmed.order_id, platform.order_id],
          },
        },
      }),
    ).toBe(0);
    expect((await savedOrder(confirmed.order_id)).total.toFixed(2)).toBe(
      '250.00',
    );
  });

  it('IT-DSC-003: Given a discounted paid order and a plain paid order When a supervisor reads their payments Then each payment carries its discount or null', async () => {
    const pay = async (orderId: string, amount_tendered: number) => {
      const response = await request(
        `/orders/${orderId}/payment`,
        'POST',
        { payment_method: 'CASH', amount_tendered },
        1,
      );
      expect(response.status).toBe(201);
      return json(response);
    };

    const discounted = await draft();
    expect((await confirm(discounted.order_id)).status).toBe(200);
    const applied = await request(
      `/orders/${discounted.order_id}/discount`,
      'POST',
      {
        discount_type: 'PWD',
        id_number: 'PWD-2026-000002',
        holder_name: 'Maria Clara',
      },
      1,
    );
    expect(applied.status).toBe(201);
    const discountedPayment = await pay(discounted.order_id, 200);

    const plain = await draft();
    expect((await confirm(plain.order_id)).status).toBe(200);
    const plainPayment = await pay(plain.order_id, 250);

    const expectedDiscount = {
      discount_type: 'PWD',
      holder_name: 'Maria Clara',
      vat_exempt_amount: '26.79',
      discount_amount: '44.64',
      applied_at: expect.any(String) as unknown,
    };

    const byOrder = await request(
      `/payments/order/${discounted.order_id}`,
      'GET',
      undefined,
      0,
    );
    expect(byOrder.status).toBe(200);
    const byOrderBody = await json(byOrder);
    expect(byOrderBody).toMatchObject({
      payment_id: discountedPayment.payment_id,
      amount: '178.57',
      discount: expectedDiscount,
    });
    // the ID number stays on the order detail
    expect(byOrderBody.discount).not.toHaveProperty('id_number');
    expect(byOrderBody).not.toHaveProperty('order');

    const byId = await request(
      `/payments/${plainPayment.payment_id as string}`,
      'GET',
      undefined,
      0,
    );
    expect(byId.status).toBe(200);
    expect(await json(byId)).toMatchObject({ amount: '250', discount: null });

    // newest first, so both new payments are on the first page
    const list = await json(
      await request('/payments?limit=100', 'GET', undefined, 0),
    );
    const listed = list.data as Record<string, unknown>[];
    const found = (paymentId: unknown) => {
      for (const payment of listed) {
        if (payment.payment_id === paymentId) {
          return payment;
        }
      }
      return undefined;
    };
    expect(found(discountedPayment.payment_id)).toMatchObject({
      discount: expectedDiscount,
    });
    expect(found(plainPayment.payment_id)).toMatchObject({ discount: null });
  });

  it.each([
    [0, 201],
    [1, 201],
    [2, 201],
    [3, 201],
    [4, 403],
    [5, 403],
    [-1, 401],
  ])(
    'IT-ORD-003 Given session %s When creating an order Then return %s',
    async (user, status) => {
      expect((await request('/orders', 'POST', orderBody(), user)).status).toBe(
        status,
      );
    },
  );

  it('IT-ORD-004 Given a GrabFood draft When confirming Then save a queued ticket and keep restricted recipe notes private', async () => {
    await channel();
    const order = await draft('GRABFOOD');
    const before = await savedOrder(order.order_id);
    expect(before.kitchen_tickets_order).toBeNull();
    expect(before.order_items_order[0].unit_price.toString()).toBe('120');
    expect(before.order_items_order[0].applied_recipe_id).toBe(
      fixture.recipe.recipe_id,
    );

    const confirmed = await confirm(order.order_id);

    expect(confirmed.status).toBe(200);
    const response = await json(confirmed);
    expect(response.order_code).toBe(before.order_code);
    expect(JSON.stringify(response)).not.toContain('Restricted fixture notes');
    const saved = await savedOrder(order.order_id);
    expect(saved.status).toBe('CONFIRMED');
    expect(saved.kitchen_tickets_order).toMatchObject({
      order_code: before.order_code,
      status: 'QUEUED',
      created_by_id: fixture.users[1].user_id,
    });
    expect(saved.kitchen_tickets_order?.ticket_number).toMatch(/^T-\d{3,}$/);
    expect(
      saved.order_items_order[0].order_item_modifiers_order_item[0],
    ).toMatchObject({ modifier_name: 'Extra rice' });
    expect(
      saved.order_items_order[0].order_item_modifiers_order_item[0].additional_price.toString(),
    ).toBe('25');
  });

  it('IT-ORD-005 Given simultaneous confirmations When both finish Then one succeeds and one ticket is saved', async () => {
    const order = await draft();
    const responses = await Promise.all([
      confirm(order.order_id),
      confirm(order.order_id),
    ]);
    const statuses = [responses[0].status, responses[1].status];
    expect(statuses).toContain(200);
    // The loser fails the draft check (409) or the guarded update (404).
    const loser = statuses[0] === 200 ? statuses[1] : statuses[0];
    expect([404, 409]).toContain(loser);
    expect(
      await prisma.kitchenTicket.count({ where: { order_id: order.order_id } }),
    ).toBe(1);
  });

  it('IT-ORD-006 Given ticket creation fails after the order is confirmed When confirming Then roll back the confirmation and allow a retry', async () => {
    const order = await draft();
    const before = await savedOrder(order.order_id);
    const failure = jest
      .spyOn(app.get(KitchenTicketService), 'createForOrder')
      .mockRejectedValueOnce(new Error('Injected ticket failure'));
    try {
      expect((await confirm(order.order_id)).status).toBe(500);
    } finally {
      failure.mockRestore();
    }
    expect(await savedOrder(order.order_id)).toEqual(before);
    expect(
      await prisma.kitchenTicket.count({ where: { order_id: order.order_id } }),
    ).toBe(0);

    expect((await confirm(order.order_id)).status).toBe(200);
    expect(
      await prisma.kitchenTicket.count({ where: { order_id: order.order_id } }),
    ).toBe(1);
  });

  it('IT-ORD-007 Given a price change after the draft is created When confirming Then keep the draft price', async () => {
    const record = await channel();
    const order = await draft('GRABFOOD');
    await prisma.menuItemChannel.update({
      where: { menu_item_channel_id: record.menu_item_channel_id },
      data: { price: 150 },
    });

    expect((await confirm(order.order_id)).status).toBe(200);

    const confirmed = await savedOrder(order.order_id);
    expect(confirmed.order_items_order[0].unit_price.toString()).toBe('120');
    expect(confirmed.total.toFixed(2)).toBe('290.00');
  });

  it.each(
    (['GRABFOOD', 'FOODPANDA'] as const).flatMap((order_channel) =>
      (
        ['merchant_store_reference', 'external_order_reference'] as const
      ).flatMap((field) =>
        [undefined, null, '', '   '].map((value) => ({
          order_channel,
          field,
          value,
        })),
      ),
    ),
  )(
    'IT-ORD-009 rejects $order_channel with $field=$value before persistence',
    async ({ order_channel, field, value }) => {
      const orders = await prisma.order.count();
      const lastNumber = await lastOrderNumber();

      const response = await request(
        '/orders',
        'POST',
        { ...orderBody(order_channel), [field]: value },
        1,
      );

      expect(response.status).toBe(400);
      expect(await prisma.order.count()).toBe(orders);
      expect(await lastOrderNumber()).toBe(lastNumber);
    },
  );

  it('IT-ORD-015 concurrent confirmations of different orders get unique ticket numbers', async () => {
    const first = await draft();
    const second = await draft();

    const responses = await Promise.all([
      confirm(first.order_id),
      confirm(second.order_id, 0),
    ]);

    expect([responses[0].status, responses[1].status]).toEqual([200, 200]);
    const tickets = await prisma.kitchenTicket.findMany({
      where: { order_id: { in: [first.order_id, second.order_id] } },
    });
    expect(tickets).toHaveLength(2);
    expect(tickets[0].ticket_number).not.toBe(tickets[1].ticket_number);
  });

  it('IT-ORD-016 rolls back the order, its lines and its number when saving the totals fails, then allows a retry', async () => {
    const orders = await prisma.order.count();
    const lines = await prisma.orderItem.count();
    const lastNumber = await lastOrderNumber();
    const failure = jest
      .spyOn(app.get(OrdersService), 'setTotals')
      .mockRejectedValueOnce(new Error('Injected failure after the lines'));
    try {
      expect((await request('/orders', 'POST', orderBody(), 1)).status).toBe(
        500,
      );
    } finally {
      failure.mockRestore();
    }
    expect(await prisma.order.count()).toBe(orders);
    expect(await prisma.orderItem.count()).toBe(lines);
    expect(await lastOrderNumber()).toBe(lastNumber);

    const recovered = await draft();
    expect(recovered.order_number).toBe(lastNumber + 1);
  });

  it('IT-ORD-017 rolls back a platform confirmation when its payment fails, then recovers with one ticket and one payment', async () => {
    await channel();
    const order = await draft('GRABFOOD');
    const before = await savedOrder(order.order_id);
    const failure = jest
      .spyOn(app.get(PaymentsService), 'recordPlatformPayment')
      .mockRejectedValueOnce(new Error('Injected payment failure'));
    try {
      expect((await confirm(order.order_id)).status).toBe(500);
    } finally {
      failure.mockRestore();
    }
    expect(await savedOrder(order.order_id)).toEqual(before);
    expect(
      await prisma.payment.count({ where: { order_id: order.order_id } }),
    ).toBe(0);

    const recovered = await confirm(order.order_id);
    expect(recovered.status).toBe(200);
    expect(await json(recovered)).toMatchObject({ payment_status: 'PAID' });
    expect(
      await prisma.kitchenTicket.count({ where: { order_id: order.order_id } }),
    ).toBe(1);
    expect(
      await prisma.payment.count({ where: { order_id: order.order_id } }),
    ).toBe(1);
  });

  it('IT-ORD-043: Given saved orders, When listing GET /orders, Then filters and per-status counts come from the database', async () => {
    const first = await draft();
    const second = await draft();
    expect((await confirm(second.order_id)).status).toBe(200);
    await pay(second.order_id);
    type Page = {
      data: Record<string, unknown>[];
      meta: { total: number; counts: Record<string, number> };
    };
    const list = async (query: string) => {
      const response = await request(`/orders?${query}`);
      expect(response.status).toBe(200);
      return (await response.json()) as Page;
    };
    const ours = (page: Page) => {
      const ids: unknown[] = [];
      for (const row of page.data) {
        if (row.order_id === first.order_id || row.order_id === second.order_id)
          ids.push(row.order_id);
      }
      return ids;
    };

    const all = await list('limit=100');
    expect(ours(all)).toEqual([second.order_id, first.order_id]);
    const secondRow = all.data.find((row) => row.order_id === second.order_id);
    expect(secondRow).toMatchObject({
      order_code: second.order_code,
      status: 'CONFIRMED',
      payment_status: 'PAID',
    });
    expect(secondRow).not.toHaveProperty('order_items_order');
    expect(all.meta.counts.all).toBe(all.meta.total);
    expect(all.meta.counts.DRAFT).toBeGreaterThanOrEqual(1);
    expect(all.meta.counts.CONFIRMED).toBeGreaterThanOrEqual(1);

    const drafts = await list('status=DRAFT&limit=100');
    expect(ours(drafts)).toEqual([first.order_id]);
    expect(drafts.meta.total).toBe(drafts.meta.counts.DRAFT);
    expect(drafts.meta.counts.all).toBe(all.meta.counts.all);

    const paid = await list('payment_status=PAID&limit=100');
    expect(ours(paid)).toEqual([second.order_id]);

    const searched = await list(
      `search=${encodeURIComponent(`  ${second.order_code.toLowerCase()} `)}`,
    );
    expect(searched.data.map((row) => row.order_id)).toEqual([second.order_id]);

    expect((await list('from=2000-01-01&to=2000-01-02')).meta.total).toBe(0);
    expect(
      (await request(`/orders?from=2026-11-14&to=2026-11-01`)).status,
    ).toBe(400);
  });

  it("IT-ORD-050: Given today's orders in every payment and lifecycle state, When listing GET /orders/unpaid/today, Then only confirmed unpaid orders from today are returned, oldest first", async () => {
    const confirmNew = async (paid: boolean) => {
      const order = await draft();
      expect((await confirm(order.order_id)).status).toBe(200);
      if (paid) await pay(order.order_id);
      return order.order_id;
    };
    const unconfirmed = (await draft()).order_id;
    const oldest = await confirmNew(false);
    const newest = await confirmNew(false);
    const paid = await confirmNew(true);
    const cancelled = await confirmNew(false);
    await prisma.order.update({
      where: { order_id: cancelled },
      data: { status: 'CANCELLED' },
    });
    const yesterday = await confirmNew(false);
    await prisma.order.update({
      where: { order_id: yesterday },
      data: { order_date: new Date('2000-01-01T00:00:00.000Z') },
    });

    const response = await request('/orders/unpaid/today?limit=100');
    expect(response.status).toBe(200);
    const page = (await response.json()) as {
      data: Record<string, unknown>[];
      meta: Record<string, number>;
    };
    const fixtureIds = [
      unconfirmed,
      oldest,
      newest,
      paid,
      cancelled,
      yesterday,
    ];
    const rows: Record<string, unknown>[] = [];
    for (const row of page.data) {
      if (fixtureIds.includes(row.order_id as string)) rows.push(row);
    }
    expect(rows.map((row) => row.order_id)).toEqual([oldest, newest]);
    expect(rows[0]).toMatchObject({
      status: 'CONFIRMED',
      payment_status: 'UNPAID',
    });
    expect(rows[0]).not.toHaveProperty('order_items_order');
    expect(page.meta).toMatchObject({ page: 1, limit: 100 });

    const { order_code } = await savedOrder(newest);
    const searched = await request(
      `/orders/unpaid/today?search=${encodeURIComponent(`  ${order_code.toLowerCase()} `)}`,
    );
    expect(
      ((await searched.json()) as { data: { order_id: string }[] }).data.map(
        (row) => row.order_id,
      ),
    ).toEqual([newest]);
  });

  it('IT-ORD-059: Given unpaid orders that were cancelled or voided, When listing GET /orders with payment_status=UNPAID, Then they are left out of the rows and every count', async () => {
    const confirmNew = async () => {
      const order = await draft();
      expect((await confirm(order.order_id)).status).toBe(200);
      return order.order_id;
    };
    const open = await confirmNew();
    const cancelled = await confirmNew();
    const voided = await confirmNew();
    await prisma.order.update({
      where: { order_id: cancelled },
      data: { status: 'CANCELLED' },
    });
    await prisma.order.update({
      where: { order_id: voided },
      data: { status: 'VOIDED' },
    });

    type Page = {
      data: { order_id: string }[];
      meta: { total: number; counts: Record<string, number> };
    };
    const list = async (query: string) => {
      const response = await request(`/orders?${query}`);
      expect(response.status).toBe(200);
      return (await response.json()) as Page;
    };
    const ours = (page: Page) =>
      page.data
        .map((row) => row.order_id)
        .filter((id) => [open, cancelled, voided].includes(id));

    const unpaid = await list('payment_status=UNPAID&limit=100');
    expect(ours(unpaid)).toEqual([open]);
    expect(unpaid.meta.counts.CANCELLED).toBe(0);
    expect(unpaid.meta.counts.VOIDED).toBe(0);
    expect(unpaid.meta.counts.all).toBe(unpaid.meta.total);

    // Asking for those statuses directly still finds nothing unpaid.
    expect(
      ours(await list('status=CANCELLED&payment_status=UNPAID&limit=100')),
    ).toEqual([]);
    expect(
      ours(await list('status=VOIDED&payment_status=UNPAID&limit=100')),
    ).toEqual([]);

    // Without the payment filter they're still listed under their own status.
    expect(ours(await list('status=CANCELLED&limit=100'))).toEqual([cancelled]);
    expect(ours(await list('status=VOIDED&limit=100'))).toEqual([voided]);
  });

  it('IT-ORD-021: assigns consecutive daily codes across channels and keeps cancelled draft numbers', async () => {
    await channel();
    const first = await draft();
    const saved = await savedOrder(first.order_id);
    expect(saved.order_code).toBe(orderCode(first.order_number));
    expect(saved.order_date).toEqual(await manilaToday());
    await prisma.order.update({
      where: { order_id: first.order_id },
      data: { status: 'CANCELLED' },
    });

    const second = await draft('DINE_IN');
    const platform = await draft('GRABFOOD');

    expect(second).toMatchObject({
      order_number: first.order_number + 1,
      order_code: orderCode(first.order_number + 1),
    });
    expect(platform).toMatchObject({
      order_number: first.order_number + 2,
      order_code: orderCode(first.order_number + 2),
    });
  });

  it('IT-ORD-022: shares one daily sequence across brands', async () => {
    const first = await draft();
    const item = await otherBrandItem();

    const response = await request(
      '/orders',
      'POST',
      {
        ...orderBody(),
        lines: [{ menu_item_id: item.menu_item_id, quantity: 1 }],
      },
      2,
    );

    expect(response.status).toBe(201);
    expect(await json(response)).toMatchObject({
      order_code: orderCode(first.order_number + 1),
      order_number: first.order_number + 1,
    });
  });

  it('IT-ORD-023: assigns different codes to simultaneous creates', async () => {
    const lastNumber = await lastOrderNumber();
    const responses = await Promise.all([
      request('/orders', 'POST', orderBody(), 1),
      request('/orders', 'POST', orderBody(), 1),
      request('/orders', 'POST', orderBody(), 1),
      request('/orders', 'POST', orderBody(), 1),
    ]);
    const numbers: number[] = [];
    const codes = new Set<unknown>();
    for (const response of responses) {
      expect(response.status).toBe(201);
      const order = await json(response);
      numbers.push(order.order_number as number);
      codes.add(order.order_code);
    }

    expect(numbers.sort((a, b) => a - b)).toEqual([
      lastNumber + 1,
      lastNumber + 2,
      lastNumber + 3,
      lastNumber + 4,
    ]);
    expect(codes.size).toBe(4);
  });

  it("IT-ORD-026: continues a seeded counter for today's date", async () => {
    const order_date = await manilaToday();
    const seeded = (await lastOrderNumber()) + 17;
    await prisma.orderDailyCounter.upsert({
      where: { order_date },
      create: { order_date, last_number: seeded },
      update: { last_number: seeded },
    });

    const order = await draft();

    expect(order).toMatchObject({
      order_number: seeded + 1,
      order_code: orderCode(seeded + 1),
    });
  });
});

describe('Cancel order HTTP API', () => {
  const orderId = '22222222-2222-4222-8222-222222222222';
  const actorId = '33333333-3333-4333-8333-333333333333';
  const allowedRoles: UserRole[] = [UserRole.SUPERVISOR, UserRole.SUPERADMIN];
  const auth = { validateSession: jest.fn() };
  const orderFlow = { cancel: jest.fn() };
  let app: INestApplication;
  let url: string;

  beforeAll(async () => {
    const module = await Test.createTestingModule({
      controllers: [OrderFlowController],
      providers: [
        { provide: OrderFlowService, useValue: orderFlow },
        { provide: AuthService, useValue: auth },
      ],
    }).compile();
    app = module.createNestApplication();
    app.useLogger(false);
    app.setGlobalPrefix('api');
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.listen(0, '127.0.0.1');
    url = await app.getUrl();
  });

  beforeEach(() => {
    jest.resetAllMocks();
    signInAs(UserRole.SUPERVISOR);
    orderFlow.cancel.mockResolvedValue({
      order_id: orderId,
      status: 'CANCELLED',
    });
  });

  afterAll(async () => app?.close());

  function signInAs(role: UserRole) {
    auth.validateSession.mockResolvedValue({
      user: { user_id: actorId, role },
    });
  }

  function cancel(
    body: unknown = { cancellation_reason: 'Customer request' },
    token = true,
    order = orderId,
  ) {
    return fetch(`${url}/api/orders/${order}/cancel`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: 'Bearer test-session' } : {}),
      },
      body: JSON.stringify(body),
    });
  }

  it.each(allowedRoles)(
    'IT-ORD-029: allows %s and takes the actor from the session',
    async (role) => {
      signInAs(role);
      const response = await cancel();
      expect(response.status).toBe(200);
      expect(await response.json()).toMatchObject({
        order_id: orderId,
        status: 'CANCELLED',
      });
      expect(orderFlow.cancel).toHaveBeenCalledWith(orderId, actorId, {
        cancellation_reason: 'Customer request',
      });
    },
  );

  it.each([
    { cancellation_reason: '' },
    { cancellation_reason: '   ' },
    { cancellation_reason: 123 },
    { cancellation_reason: 'x'.repeat(1001) },
    { cancellation_reason: 'Customer request', cancelled_by_id: actorId },
  ])('IT-ORD-030: rejects invalid or extra body fields: %p', async (body) => {
    expect((await cancel(body)).status).toBe(400);
    expect(orderFlow.cancel).not.toHaveBeenCalled();
  });

  it('IT-ORD-031: requires authentication', async () => {
    expect((await cancel(undefined, false)).status).toBe(401);
    expect(orderFlow.cancel).not.toHaveBeenCalled();
  });

  it.each(
    Object.values(UserRole).filter((role) => !allowedRoles.includes(role)),
  )('IT-ORD-032: rejects other role %s', async (role) => {
    signInAs(role);
    expect((await cancel()).status).toBe(403);
    expect(orderFlow.cancel).not.toHaveBeenCalled();
  });

  it('IT-ORD-033: returns 404 for a missing order', async () => {
    orderFlow.cancel.mockRejectedValueOnce(new NotFoundException());
    expect((await cancel()).status).toBe(404);
    expect(orderFlow.cancel).toHaveBeenCalled();
  });

  it('IT-ORD-034: rejects a malformed order ID', async () => {
    expect((await cancel(undefined, true, 'invalid')).status).toBe(400);
    expect(orderFlow.cancel).not.toHaveBeenCalled();
  });
});

describe('Order detail HTTP API', () => {
  const orderId = '22222222-2222-4222-8222-222222222222';
  const actorId = '33333333-3333-4333-8333-333333333333';
  const allowedRoles: UserRole[] = [
    UserRole.CASHIER_STAFF,
    UserRole.SUPERVISOR,
    UserRole.SUPERADMIN,
    UserRole.KITCHEN_HEAD,
    UserRole.KITCHEN_STAFF,
  ];
  const auth = { validateSession: jest.fn() };
  const service = { findOne: jest.fn() };
  let app: INestApplication;
  let url: string;

  beforeAll(async () => {
    const module = await Test.createTestingModule({
      controllers: [OrdersController],
      providers: [
        { provide: OrdersService, useValue: service },
        { provide: AuthService, useValue: auth },
      ],
    }).compile();
    app = module.createNestApplication();
    app.useLogger(false);
    app.setGlobalPrefix('api');
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.listen(0, '127.0.0.1');
    url = await app.getUrl();
  });

  beforeEach(() => {
    jest.resetAllMocks();
    signInAs(UserRole.CASHIER_STAFF);
    service.findOne.mockResolvedValue({ order_id: orderId, status: 'QUEUED' });
  });

  afterAll(async () => app?.close());

  function signInAs(role: UserRole) {
    auth.validateSession.mockResolvedValue({
      user: { user_id: actorId, role },
    });
  }

  function getOrder(token = true, order = orderId) {
    return fetch(`${url}/api/orders/${order}`, {
      headers: token ? { Authorization: 'Bearer test-session' } : {},
    });
  }

  it.each(allowedRoles)(
    'IT-ORD-035: allows %s to read an order',
    async (role) => {
      signInAs(role);
      const response = await getOrder();
      expect(response.status).toBe(200);
      expect(await response.json()).toMatchObject({
        order_id: orderId,
        status: 'QUEUED',
      });
      expect(service.findOne).toHaveBeenCalledWith(orderId);
    },
  );

  it('IT-ORD-036: requires authentication', async () => {
    expect((await getOrder(false)).status).toBe(401);
    expect(service.findOne).not.toHaveBeenCalled();
  });

  it.each(
    Object.values(UserRole).filter((role) => !allowedRoles.includes(role)),
  )('IT-ORD-037: rejects other role %s', async (role) => {
    signInAs(role);
    expect((await getOrder()).status).toBe(403);
    expect(service.findOne).not.toHaveBeenCalled();
  });

  it('IT-ORD-038: returns 404 for a missing order', async () => {
    service.findOne.mockRejectedValueOnce(new NotFoundException());
    expect((await getOrder()).status).toBe(404);
    expect(service.findOne).toHaveBeenCalled();
  });

  it('IT-ORD-039: rejects a malformed order ID', async () => {
    expect((await getOrder(true, 'invalid')).status).toBe(400);
    expect(service.findOne).not.toHaveBeenCalled();
  });
});

describe('All orders HTTP API', () => {
  const actorId = '33333333-3333-4333-8333-333333333333';
  const allowedRoles: UserRole[] = [
    UserRole.SUPERVISOR,
    UserRole.CASHIER_STAFF,
    UserRole.SUPERADMIN,
  ];
  const auth = { validateSession: jest.fn() };
  const service = { findOverview: jest.fn(), findUnpaidToday: jest.fn() };
  let app: INestApplication;
  let url: string;

  beforeAll(async () => {
    const module = await Test.createTestingModule({
      controllers: [AllOrdersController],
      providers: [
        { provide: OrdersService, useValue: service },
        { provide: AuthService, useValue: auth },
      ],
    }).compile();
    app = module.createNestApplication();
    app.useLogger(false);
    app.setGlobalPrefix('api');
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.listen(0, '127.0.0.1');
    url = await app.getUrl();
  });

  beforeEach(() => {
    jest.resetAllMocks();
    signInAs(UserRole.CASHIER_STAFF);
    service.findOverview.mockResolvedValue({ data: [], meta: { total: 0 } });
    service.findUnpaidToday.mockResolvedValue([]);
  });

  afterAll(async () => app?.close());

  function signInAs(role: UserRole) {
    auth.validateSession.mockResolvedValue({
      user: { user_id: actorId, role },
    });
  }

  function listOrders(query = '', token = true) {
    return fetch(`${url}/api/orders${query}`, {
      headers: token ? { Authorization: 'Bearer test-session' } : {},
    });
  }

  it.each(allowedRoles)(
    'IT-ORD-044: Given %s, When listing orders, Then pass the typed, trimmed query to the service',
    async (role) => {
      signInAs(role);
      const response = await listOrders(
        '?page=2&limit=15&search=%20ord-01%20&status=PREPARING&payment_status=UNPAID&from=2026-11-01&to=2026-11-14',
      );
      expect(response.status).toBe(200);
      expect(service.findOverview).toHaveBeenCalledWith({
        page: 2,
        limit: 15,
        search: 'ord-01',
        status: 'PREPARING',
        payment_status: 'UNPAID',
        from: '2026-11-01',
        to: '2026-11-14',
      });
    },
  );

  it('IT-ORD-045: Given no session, When listing orders, Then return 401', async () => {
    expect((await listOrders('', false)).status).toBe(401);
    expect(service.findOverview).not.toHaveBeenCalled();
  });

  it.each(
    Object.values(UserRole).filter((role) => !allowedRoles.includes(role)),
  )(
    'IT-ORD-046: Given %s, When listing orders, Then return 403',
    async (role) => {
      signInAs(role);
      expect((await listOrders()).status).toBe(403);
      expect(service.findOverview).not.toHaveBeenCalled();
    },
  );

  it.each([
    '?status=QUEUED',
    '?brand_id=11111111-1111-4111-8111-111111111111',
    '?payment_status=OWED',
    '?from=14-11-2026',
    '?to=2026-02-30',
    '?search=' + 'x'.repeat(65),
    '?limit=101',
    '?page=0',
    '?order_channel=DINE_IN',
  ])(
    'IT-ORD-047: Given the invalid query %s, When listing orders, Then return 400',
    async (query) => {
      expect((await listOrders(query)).status).toBe(400);
      expect(service.findOverview).not.toHaveBeenCalled();
    },
  );

  it.each(
    Object.values(UserRole).map((role) => [
      role,
      allowedRoles.includes(role) ? 200 : 403,
    ]),
  )(
    "IT-ORD-051: Given %s, When listing today's unpaid orders, Then return %i",
    async (role, status) => {
      signInAs(role);
      expect((await listOrders('/unpaid/today')).status).toBe(status);
      expect(service.findUnpaidToday).toHaveBeenCalledTimes(
        status === 200 ? 1 : 0,
      );
    },
  );

  it.each(allowedRoles)(
    "IT-ORD-053: Given %s, When listing today's unpaid orders with a query, Then pass the typed, trimmed query to the service",
    async (role) => {
      signInAs(role);
      const response = await listOrders(
        '/unpaid/today?page=3&limit=20&search=%20ord-01%20',
      );
      expect(response.status).toBe(200);
      expect(service.findUnpaidToday).toHaveBeenCalledWith({
        page: 3,
        limit: 20,
        search: 'ord-01',
      });
    },
  );

  it.each([
    '?page=0',
    '?limit=101',
    '?search=' + 'x'.repeat(65),
    '?status=CONFIRMED',
    '?payment_status=PAID',
  ])(
    "IT-ORD-054: Given the invalid query %s, When listing today's unpaid orders, Then return 400",
    async (query) => {
      expect((await listOrders(`/unpaid/today${query}`)).status).toBe(400);
      expect(service.findUnpaidToday).not.toHaveBeenCalled();
    },
  );

  it("IT-ORD-052: Given no session, When listing today's unpaid orders, Then return 401", async () => {
    expect((await listOrders('/unpaid/today', false)).status).toBe(401);
    expect(service.findUnpaidToday).not.toHaveBeenCalled();
  });
});
