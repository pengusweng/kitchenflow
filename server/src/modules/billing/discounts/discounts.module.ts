import { Module } from '@nestjs/common';
import { OrdersModule } from '../../orders/orders/orders.module';
import { DiscountsRepository } from './discounts.repository';
import { DiscountsService } from './discounts.service';

/** Discount rules and storage. The route lives in order-flow, which owns the transaction. */
@Module({
  imports: [OrdersModule],
  providers: [DiscountsService, DiscountsRepository],
  exports: [DiscountsService],
})
export class DiscountsModule {}
