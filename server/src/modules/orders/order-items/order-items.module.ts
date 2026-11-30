import { Module } from '@nestjs/common';
import { MenuItemsModule } from '../../menu/menu-items/menu-items.module';
import { OrderItemsRepository } from './order-items.repository';
import { OrderItemsService } from './order-items.service';

@Module({
  imports: [MenuItemsModule],
  providers: [OrderItemsService, OrderItemsRepository],
  exports: [OrderItemsService, OrderItemsRepository],
})
export class OrderItemsModule {}
