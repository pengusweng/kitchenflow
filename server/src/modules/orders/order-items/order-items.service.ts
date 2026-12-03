import { BadRequestException, Injectable, Logger } from '@nestjs/common';
import { OrderChannel, Prisma } from '@prisma/client';
import { CreateOrderItemDTO } from './dto/create-order-item.dto';
import {
  OrderItemSnapshot,
  OrderItemsRepository,
} from './order-items.repository';
import { MenuItemsService } from '../../menu/menu-items/menu-items.service';
import { DetailedMenuItem } from '../../menu/menu-items/menu-items.repository';
import { isPlatformChannel } from '../../billing/payments/payment-rules';

@Injectable()
export class OrderItemsService {
  private readonly logger = new Logger(OrderItemsService.name);
  constructor(
    private readonly repository: OrderItemsRepository,
    private readonly menuItems: MenuItemsService,
  ) {}

  /** Prices the lines from the current menu and saves them under the order. */
  async create(
    orderId: string,
    channel: OrderChannel,
    dto: CreateOrderItemDTO[],
    tx: Prisma.TransactionClient,
  ) {
    this.logger.debug(
      `Creating ${dto.length} order items for order ${orderId}`,
    );

    const snapshots = await this.extractSnapshots(channel, dto, tx);
    await this.repository.createMany(orderId, snapshots, tx);

    this.logger.log(
      `Created ${snapshots.length} order items for order ${orderId}.`,
    );

    return snapshots;
  }

  async extractSnapshots(
    channel: OrderChannel,
    dto: CreateOrderItemDTO[],
    tx: Prisma.TransactionClient,
  ) {
    const snapshots: OrderItemSnapshot[] = [];

    for (const item of dto) {
      const menu = await this.menuItems.findOneDetailed(
        item.menu_item_id,
        channel,
        tx,
      );

      this.assertMenuAvailability(menu, channel);

      const modifiers: OrderItemSnapshot['modifiers'] = [];

      for (const modifierId of item.modifier_ids ?? []) {
        const menuModifier = this.assertModifierAvailability(menu, modifierId);

        modifiers.push({
          modifier_id: modifierId,
          modifier_name: menuModifier.modifier.name,
          additional_price: menuModifier.additional_price,
        });
      }

      const override = menu.menu_item_channels_menu_item[0];

      snapshots.push({
        menu_item_id: menu.menu_item_id,
        item_name: menu.name,
        quantity: item.quantity,
        unit_price: override?.price ?? menu.base_price,
        notes: item.notes ?? null,
        applied_recipe_id: menu.recipe_id,
        modifiers,
      });
    }

    return snapshots;
  }

  private assertMenuAvailability(
    menu: DetailedMenuItem,
    channel: OrderChannel,
  ) {
    if (!menu.is_available || !menu.is_active) {
      this.logger.warn(`Menu item is not available`);

      throw new BadRequestException({
        code: 'UNAVAILABLE_MENU_ITEM',
        message: `Menu item ${menu.name} is not available`,
      });
    }

    if (!menu.recipe || !menu.recipe.is_active) {
      this.logger.warn(`Menu item has no active recipe.`);

      throw new BadRequestException({
        code: 'MENU_ITEM_NO_ACTIVE_RECIPE',
        message: `Menu item ${menu.name} has no active recipe.`,
      });
    }

    const override = menu.menu_item_channels_menu_item[0];

    if (isPlatformChannel(channel) && !override) {
      this.logger.warn(`Menu item has no platform channel price.`);

      throw new BadRequestException({
        code: 'MENU_ITEM_NOT_ON_CHANNEL',
        message: `Menu item ${menu.name} has no ${channel} price.`,
      });
    }

    if (override && !override.is_available) {
      this.logger.warn(
        `Menu item ${menu.menu_item_id} is unavailable on ${channel}.`,
      );

      throw new BadRequestException({
        code: 'MENU_ITEM_UNAVAILABLE_ON_CHANNEL',
        message: `${menu.name} is unavailable on ${channel}.`,
      });
    }
  }

  private assertModifierAvailability(
    menu: DetailedMenuItem,
    modifierId: string,
  ) {
    const menuModifiers = menu.menu_item_modifiers_menu_item;

    for (const menuModifier of menuModifiers) {
      if (menuModifier.modifier_id !== modifierId) {
        continue;
      }

      if (!menuModifier.modifier.is_active) {
        this.logger.warn(`Modifier ${menuModifier.modifier_id} is not active.`);

        throw new BadRequestException({
          code: 'MODIFIER_NOT_ACTIVE',
          message: `Modifier ${menuModifier.modifier.name} is not active.`,
        });
      }

      return menuModifier;
    }

    this.logger.warn(
      `Modifier ${modifierId} is not on menu item ${menu.menu_item_id}`,
    );

    throw new BadRequestException({
      code: 'MODIFIER_NOT_ON_MENU_ITEM',
      message: `Modifier is not available for ${menu.name}.`,
    });
  }

  /** The order's subtotal: every line's total added together, before discounts. */
  subtotal(lines: OrderItemSnapshot[]): Prisma.Decimal {
    let subtotal = new Prisma.Decimal(0);

    for (const line of lines) {
      subtotal = subtotal.plus(this.lineTotal(line));
    }

    return subtotal;
  }

  /** quantity × (unit price + each modifier's additional price) */
  private lineTotal(line: OrderItemSnapshot): Prisma.Decimal {
    let unitPrice = new Prisma.Decimal(line.unit_price);

    for (const modifier of line.modifiers) {
      unitPrice = unitPrice.plus(modifier.additional_price);
    }

    return unitPrice.times(line.quantity);
  }
}
