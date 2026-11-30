import { BadRequestException, Logger } from '@nestjs/common';
import { OrderChannel, Prisma } from '@prisma/client';
import { MenuItemsService } from '../../../menu/menu-items/menu-items.service';
import { CreateOrderItemDTO } from '../dto/create-order-item.dto';
import {
  OrderItemSnapshot,
  OrderItemsRepository,
} from '../order-items.repository';
import { OrderItemsService } from '../order-items.service';

describe('OrderItemsService', () => {
  const orderId = 'order';
  const tx = {} as Prisma.TransactionClient;

  let menuItems: { findOneDetailed: jest.Mock };
  let repository: { createMany: jest.Mock };
  let service: OrderItemsService;

  // An active, available menu item at 189 pesos with an active recipe and
  // one active modifier (extra cheese, 15 pesos).
  function menuItem(overrides: object = {}) {
    return {
      menu_item_id: 'burger',
      name: 'Burger',
      base_price: new Prisma.Decimal('189.00'),
      is_active: true,
      is_available: true,
      recipe_id: 'recipe',
      recipe: { recipe_id: 'recipe', is_active: true },
      menu_item_channels_menu_item: [],
      menu_item_modifiers_menu_item: [
        {
          modifier_id: 'cheese',
          additional_price: new Prisma.Decimal('15.00'),
          modifier: { modifier_id: 'cheese', name: 'Cheese', is_active: true },
        },
      ],
      ...overrides,
    };
  }

  function grabOverride(overrides: object = {}) {
    return {
      order_channel: OrderChannel.GRABFOOD,
      price: new Prisma.Decimal('229.00'),
      is_available: true,
      ...overrides,
    };
  }

  function line(overrides: Partial<CreateOrderItemDTO> = {}) {
    return { menu_item_id: 'burger', quantity: 2, ...overrides };
  }

  function create(channel: OrderChannel, lines: CreateOrderItemDTO[]) {
    return service.create(orderId, channel, lines, tx);
  }

  async function expectRejected(
    channel: OrderChannel,
    lines: CreateOrderItemDTO[],
    code: string,
  ) {
    const result = create(channel, lines);

    await expect(result).rejects.toBeInstanceOf(BadRequestException);
    await expect(result).rejects.toMatchObject({ response: { code } });
    expect(repository.createMany).not.toHaveBeenCalled();
  }

  beforeEach(() => {
    jest.spyOn(Logger.prototype, 'debug').mockImplementation();
    jest.spyOn(Logger.prototype, 'log').mockImplementation();
    jest.spyOn(Logger.prototype, 'warn').mockImplementation();

    menuItems = { findOneDetailed: jest.fn().mockResolvedValue(menuItem()) };
    repository = { createMany: jest.fn().mockResolvedValue(undefined) };
    service = new OrderItemsService(
      repository as unknown as OrderItemsRepository,
      menuItems as unknown as MenuItemsService,
    );
  });

  afterEach(() => jest.restoreAllMocks());

  it('UT-ORD-026: prices a line at the base price with its modifiers and saves it under the order', async () => {
    const snapshots = await create(OrderChannel.DINE_IN, [
      line({ modifier_ids: ['cheese'], notes: 'No onions' }),
    ]);

    expect(menuItems.findOneDetailed).toHaveBeenCalledWith(
      'burger',
      OrderChannel.DINE_IN,
      tx,
    );
    expect(snapshots).toEqual([
      {
        menu_item_id: 'burger',
        item_name: 'Burger',
        quantity: 2,
        unit_price: new Prisma.Decimal('189.00'),
        notes: 'No onions',
        applied_recipe_id: 'recipe',
        modifiers: [
          {
            modifier_id: 'cheese',
            modifier_name: 'Cheese',
            additional_price: new Prisma.Decimal('15.00'),
          },
        ],
      },
    ]);
    expect(repository.createMany).toHaveBeenCalledWith(orderId, snapshots, tx);
  });

  it.each([OrderChannel.GRABFOOD, OrderChannel.DINE_IN])(
    'UT-ORD-027: prices a %s line at its channel override when the menu item has one',
    async (channel) => {
      menuItems.findOneDetailed.mockResolvedValue(
        menuItem({
          menu_item_channels_menu_item: [
            grabOverride({ order_channel: channel }),
          ],
        }),
      );

      const [snapshot] = await create(channel, [line()]);

      expect(snapshot.unit_price).toEqual(new Prisma.Decimal('229.00'));
    },
  );

  it.each([
    ['inactive', { is_active: false }],
    ['unavailable', { is_available: false }],
  ])(
    'UT-ORD-028: rejects an %s menu item as UNAVAILABLE_MENU_ITEM without saving',
    async (_name, overrides) => {
      menuItems.findOneDetailed.mockResolvedValue(menuItem(overrides));

      await expectRejected(
        OrderChannel.DINE_IN,
        [line()],
        'UNAVAILABLE_MENU_ITEM',
      );
    },
  );

  it.each([
    ['no', { recipe: null, recipe_id: null }],
    ['an inactive', { recipe: { recipe_id: 'recipe', is_active: false } }],
  ])(
    'UT-ORD-029: rejects a menu item with %s recipe as MENU_ITEM_NO_ACTIVE_RECIPE without saving',
    async (_name, overrides) => {
      menuItems.findOneDetailed.mockResolvedValue(menuItem(overrides));

      await expectRejected(
        OrderChannel.DINE_IN,
        [line()],
        'MENU_ITEM_NO_ACTIVE_RECIPE',
      );
    },
  );

  it.each([OrderChannel.GRABFOOD, OrderChannel.FOODPANDA])(
    'UT-ORD-030: rejects a %s line for a menu item without a channel price as MENU_ITEM_NOT_ON_CHANNEL',
    async (channel) => {
      await expectRejected(channel, [line()], 'MENU_ITEM_NOT_ON_CHANNEL');
    },
  );

  it('UT-ORD-031: rejects a menu item turned off for the channel as MENU_ITEM_UNAVAILABLE_ON_CHANNEL', async () => {
    menuItems.findOneDetailed.mockResolvedValue(
      menuItem({
        menu_item_channels_menu_item: [grabOverride({ is_available: false })],
      }),
    );

    await expectRejected(
      OrderChannel.GRABFOOD,
      [line()],
      'MENU_ITEM_UNAVAILABLE_ON_CHANNEL',
    );
  });

  it.each([
    [
      'an inactive modifier',
      ['cheese'],
      {
        menu_item_modifiers_menu_item: [
          {
            modifier_id: 'cheese',
            additional_price: new Prisma.Decimal('15.00'),
            modifier: {
              modifier_id: 'cheese',
              name: 'Cheese',
              is_active: false,
            },
          },
        ],
      },
      'MODIFIER_NOT_ACTIVE',
    ],
    [
      'a modifier the menu item does not offer',
      ['bacon'],
      {},
      'MODIFIER_NOT_ON_MENU_ITEM',
    ],
  ])(
    'UT-ORD-032: rejects %s without saving',
    async (_name, modifier_ids, overrides, code) => {
      menuItems.findOneDetailed.mockResolvedValue(menuItem(overrides));

      await expectRejected(
        OrderChannel.DINE_IN,
        [line({ modifier_ids })],
        code,
      );
    },
  );

  it('UT-ORD-033: saves nothing when a later line is invalid', async () => {
    menuItems.findOneDetailed
      .mockResolvedValueOnce(menuItem())
      .mockResolvedValueOnce(menuItem({ is_available: false }));

    await expectRejected(
      OrderChannel.DINE_IN,
      [line(), line({ menu_item_id: 'fries' })],
      'UNAVAILABLE_MENU_ITEM',
    );
  });

  function snapshot(
    quantity: number,
    unitPrice: string,
    modifierPrices: string[] = [],
  ): OrderItemSnapshot {
    const modifiers: OrderItemSnapshot['modifiers'] = [];
    for (let index = 0; index < modifierPrices.length; index++) {
      modifiers.push({
        modifier_id: `modifier-${index}`,
        modifier_name: `Modifier ${index}`,
        additional_price: new Prisma.Decimal(modifierPrices[index]),
      });
    }

    return {
      menu_item_id: 'item',
      item_name: 'Item',
      quantity,
      unit_price: new Prisma.Decimal(unitPrice),
      notes: null,
      applied_recipe_id: 'recipe',
      modifiers,
    };
  }

  it.each([
    {
      name: '2 items at 189 with a 15 modifier and 1 item at 25 with none',
      lines: [snapshot(2, '189', ['15']), snapshot(1, '25')],
      subtotal: '433.00',
    },
    {
      name: '3 items at 50 with modifiers of 10 and 5',
      lines: [snapshot(3, '50', ['10', '5'])],
      subtotal: '195.00',
    },
    {
      name: '1 item at 0.10 and 1 item at 0.20',
      lines: [snapshot(1, '0.10'), snapshot(1, '0.20')],
      subtotal: '0.30',
    },
    { name: 'no lines', lines: [], subtotal: '0.00' },
  ])(
    'UT-ORD-034: computes a subtotal of $subtotal for $name',
    ({ lines, subtotal }) => {
      expect(service.subtotal(lines).toFixed(2)).toBe(subtotal);
    },
  );
});
