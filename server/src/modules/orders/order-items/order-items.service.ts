import { BadRequestException, Injectable } from '@nestjs/common';
import { OrderChannel, Prisma } from '@prisma/client';
import { OrderLineDTO } from './dto/order-line.dto';
import { OrderItemsRepository } from './order-items.repository';

type ItemSnapshot = Awaited<ReturnType<OrderItemsService['snapshots']>>[number];

@Injectable()
export class OrderItemsService {
  constructor(private readonly repository: OrderItemsRepository) {}

  async snapshots(
    tx: Prisma.TransactionClient,
    channel: OrderChannel,
    lines: OrderLineDTO[],
  ) {
    this.validateLines(lines);
    const snapshots = await Promise.all(
      lines.map(async (line) => {
        const menu = await this.repository.findMenuSnapshot(
          line.menu_item_id,
          channel,
          tx,
        );
        if (
          !menu ||
          !menu.is_available ||
          !menu.recipe ||
          !menu.recipe.is_active
        )
          throw new BadRequestException('Menu item or recipe is unavailable.');
        const override = menu.menu_item_channels_menu_item[0];
        if (override && !override.is_available)
          throw new BadRequestException(
            'Menu item is unavailable on this channel.',
          );
        const price = override?.price ?? menu.base_price;
        this.validatePrice(price);
        const modifiers = (line.modifier_ids ?? []).map((id) => {
          const link = menu.menu_item_modifiers_menu_item.find(
            (m) => m.modifier_id === id && m.modifier.is_active,
          );
          if (!link)
            throw new BadRequestException(
              'Modifier is unavailable for this menu item.',
            );
          this.validatePrice(link.additional_price);
          return {
            modifier_id: id,
            modifier_name: link.modifier.name,
            additional_price: link.additional_price,
          };
        });
        return {
          menu_item_id: menu.menu_item_id,
          item_name: menu.name,
          quantity: line.quantity,
          unit_price: price,
          notes: line.notes ?? null,
          applied_recipe_id: menu.recipe_id,
          recipe_snapshot: JSON.parse(
            JSON.stringify(menu.recipe),
          ) as Prisma.InputJsonValue,
          modifiers,
        };
      }),
    );
    return snapshots;
  }

  async saveSnapshots(
    ids: string[],
    snapshots: ItemSnapshot[],
    tx: Prisma.TransactionClient,
  ) {
    for (const [index, snapshot] of snapshots.entries()) {
      const { modifiers, ...data } = snapshot;
      const id = ids[index];
      await this.repository.updateItem(id, data, tx);
      for (const modifier of modifiers) {
        await this.repository.updateModifier(id, modifier, tx);
      }
    }
  }

  /** The order's subtotal: every line's total added together, before discounts. */
  subtotal(lines: ItemSnapshot[]): Prisma.Decimal {
    return lines.reduce(
      (subtotal, line) => subtotal.plus(this.lineTotal(line)),
      new Prisma.Decimal(0),
    );
  }

  /** quantity × (unit price + each modifier's additional price) */
  private lineTotal(line: ItemSnapshot): Prisma.Decimal {
    const unitPrice = line.modifiers.reduce(
      (price, modifier) => price.plus(modifier.additional_price),
      new Prisma.Decimal(line.unit_price),
    );

    return unitPrice.times(line.quantity);
  }

  private validatePrice(price: Prisma.Decimal) {
    if (!price.isFinite() || price.lt(0) || price.gt('9999999999.99'))
      throw new BadRequestException(
        'Catalog prices must be nonnegative and fit the order price field.',
      );
  }
}
