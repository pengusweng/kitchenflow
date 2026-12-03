import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
} from '@nestjs/common';
import { OrderStatus, PaymentStatus, Prisma } from '@prisma/client';
import type { SavedOrder } from '../../orders/orders/orders.repository';
import { OrdersService } from '../../orders/orders/orders.service';
import { isPlatformChannel } from '../payments/payment-rules';
import { seniorDiscount } from './discount-rules';
import { DiscountsRepository } from './discounts.repository';
import { ApplyDiscountDTO } from './dto/apply-discount.dto';

@Injectable()
export class DiscountsService {
  private readonly logger = new Logger(DiscountsService.name);

  constructor(
    private readonly discountsRepository: DiscountsRepository,
    private readonly ordersService: OrdersService,
  ) {}

  /** Saves the discount and the order's new amount due inside the caller's transaction. */
  async apply(
    dto: ApplyDiscountDTO,
    orderId: string,
    appliedById: string,
    tx: Prisma.TransactionClient,
  ) {
    this.logger.debug(
      `Applying a ${dto.discount_type} discount to order ${orderId}, by ${appliedById}`,
    );

    const order = await this.ordersService.findOne(orderId, tx);
    this.assertDiscountable(order);

    const { vatExempt, discount, total } = seniorDiscount(order.subtotal);

    const saved = await this.discountsRepository.create(
      dto,
      { vat_exempt_amount: vatExempt, discount_amount: discount },
      orderId,
      appliedById,
      tx,
    );

    await this.ordersService.setTotals(orderId, { total }, tx);

    this.logger.log(
      `Applied ${dto.discount_type} discount ${saved.order_discount_id} to order ${orderId}; total is now ${total.toFixed(2)}`,
    );

    return { ...saved, total };
  }

  // A discount changes what the customer owes, so it must come before payment.
  private assertDiscountable(order: SavedOrder) {
    if (order.status === OrderStatus.DRAFT) {
      this.logger.warn(`Order ${order.order_id} is not confirmed yet.`);

      throw new ConflictException({
        code: 'ORDER_NOT_CONFIRMED',
        message: 'Order must be confirmed before it is discounted.',
      });
    }

    if (order.status === OrderStatus.CANCELLED) {
      this.logger.warn(`Order ${order.order_id} is cancelled.`);

      throw new ConflictException({
        code: 'ORDER_CANCELLED',
        message: 'Cancelled orders cannot be discounted.',
      });
    }

    if (order.status === OrderStatus.VOIDED) {
      this.logger.warn(`Order ${order.order_id} is voided.`);

      throw new ConflictException({
        code: 'ORDER_VOIDED',
        message: 'Voided orders cannot be discounted.',
      });
    }

    if (isPlatformChannel(order.order_channel)) {
      this.logger.warn(
        `Order ${order.order_id} is a ${order.order_channel} order.`,
      );

      throw new BadRequestException({
        code: 'DISCOUNT_NOT_ALLOWED_FOR_PLATFORM',
        message: `${order.order_channel} orders are settled by the platform and cannot be discounted.`,
      });
    }

    if (order.payment_status === PaymentStatus.PAID) {
      this.logger.warn(`Order ${order.order_id} is already paid.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_PAID',
        message: 'Paid orders cannot be discounted.',
      });
    }

    if (order.payment_status === PaymentStatus.REFUNDED) {
      this.logger.warn(`Order ${order.order_id} is already refunded.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_REFUNDED',
        message: 'Refunded orders cannot be discounted.',
      });
    }

    if (order.discount_order) {
      this.logger.warn(`Order ${order.order_id} already has a discount.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_DISCOUNTED',
        message: 'Order already has a discount.',
      });
    }
  }
}
