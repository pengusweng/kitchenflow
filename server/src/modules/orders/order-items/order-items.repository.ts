import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../../shared/prisma/prisma.service';

export type OrderItemSnapshot = {
  menu_item_id: string;
  item_name: string;
  quantity: number;
  unit_price: Prisma.Decimal;
  notes: string | null;
  applied_recipe_id: string | null;
  modifiers: {
    modifier_id: string;
    modifier_name: string;
    additional_price: Prisma.Decimal;
  }[];
};

@Injectable()
export class OrderItemsRepository {
  constructor(private readonly prisma: PrismaService) {}

  async createMany(
    orderId: string,
    snapshots: OrderItemSnapshot[],
    tx: Prisma.TransactionClient,
  ) {
    const items = snapshots.map(({ modifiers, ...item }) => ({
      item: { ...item, order_item_id: randomUUID(), order_id: orderId },
      modifiers,
    }));

    await tx.orderItem.createMany({ data: items.map(({ item }) => item) });

    const modifiers = items.flatMap(({ item, modifiers }) =>
      modifiers.map((modifier) => ({
        ...modifier,
        order_item_id: item.order_item_id,
      })),
    );

    // skip the query when no line has modifiers
    if (modifiers.length) {
      await tx.orderItemModifier.createMany({ data: modifiers });
    }
  }
}
