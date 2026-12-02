import { BadRequestException, Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import { OrdersService } from '../orders/orders.service';
import { OrderItemsService } from '../order-items/order-items.service';
import { PaymentsService } from '../../billing/payments/payments.service';
import { DiscountsService } from '../../billing/discounts/discounts.service';
import { CreateOrderRequestDTO } from './dto/create-order-request.dto';
import { CancelOrderDTO } from '../orders/dto/order.dto';
import { KitchenTicketService } from '../../kitchen/kitchen-ticket/kitchen-ticket.service';
import { isPlatformChannel } from '../../billing/payments/payment-rules';
import {
  CreatePaymentDTO,
  RefundPaymentDTO,
} from '../../billing/payments/dto/payment.dto';
import { ApplyDiscountDTO } from '../../billing/discounts/dto/apply-discount.dto';
import { PaymentStatus } from '@prisma/client';

@Injectable()
export class OrderFlowService {
  private readonly logger = new Logger(OrderFlowService.name);
  constructor(
    private readonly prisma: PrismaService,
    private readonly ordersService: OrdersService,
    private readonly orderItems: OrderItemsService,
    private readonly payment: PaymentsService,
    private readonly discount: DiscountsService,
    private readonly kitchenTickets: KitchenTicketService,
  ) {}

  /**
   * Creates the draft, prices its lines from the current menu and saves the
   * totals, all or nothing. Prices are frozen here, so confirm never reprices.
   */
  async create(actorId: string, dto: CreateOrderRequestDTO) {
    const { lines, ...orderDto } = dto;

    return this.prisma.$transaction(async (tx) => {
      const order = await this.ordersService.create(actorId, orderDto, tx);

      const items = await this.orderItems.create(
        order.order_id,
        order.order_channel,
        lines,
        tx,
      );

      // no discount on a draft yet, so the amount due is the subtotal
      const subtotal = this.orderItems.subtotal(items);
      await this.ordersService.setTotals(
        order.order_id,
        { subtotal, total: subtotal },
        tx,
      );

      return this.ordersService.findOne(order.order_id, tx);
    });
  }

  /** Cancels a draft on its own, or an order with a ticket together with that ticket. */
  async cancel(orderId: string, actorId: string, dto: CancelOrderDTO) {
    const cancelledOrder = await this.prisma.$transaction(async (tx) => {
      const order = await this.ordersService.findOne(orderId, tx);

      this.ordersService.assertCancellable(order);
      const ticket = order.kitchen_tickets_order;

      if (!ticket) {
        return await this.ordersService.cancelDraft(orderId, actorId, tx);
      }

      if (!dto.cancellation_reason) {
        this.logger.warn(`Order ${orderId} has a ticket but no cancel reason.`);

        throw new BadRequestException({
          code: 'CANCELLATION_REASON_REQUIRED',
          message: 'A reason is required to cancel an order with a ticket.',
        });
      }

      await this.kitchenTickets.cancel(ticket.kitchen_ticket_id, tx);

      if (
        order.payment_status === PaymentStatus.PAID &&
        !isPlatformChannel(order.order_channel)
      ) {
        await this.payment.refund(
          orderId,
          actorId,
          { refund_reason: dto.cancellation_reason.trim() },
          tx,
        );
      }

      return this.ordersService.cancel(
        orderId,
        actorId,
        dto.cancellation_reason,
        tx,
      );
    });

    // after commit, so the kitchen board never sees a rolled-back cancel
    this.kitchenTickets.notifyChange();

    return cancelledOrder;
  }

  /** Voids a draft on its own, or a confirmed non-platform order together with its ticket. */
  async void(orderId: string, actorId: string) {
    let hasTicket = false;
    const voidedOrder = await this.prisma.$transaction(async (tx) => {
      const order = await this.ordersService.findOne(orderId, tx);
      // before the ticket, so a non-voidable, paid, or platform order is
      // reported by its own state rather than by its ticket's status
      this.ordersService.assertVoidable(order);
      const ticket = order.kitchen_tickets_order;

      if (ticket) {
        hasTicket = true;
        await this.kitchenTickets.void(ticket.kitchen_ticket_id, tx);
      }

      return this.ordersService.voidOrder(orderId, actorId, tx);
    });

    // after commit, so the kitchen board never sees a rolled-back void
    if (hasTicket) {
      this.kitchenTickets.notifyChange();
    }

    return voidedOrder;
  }

  /**
   * Confirms a draft and sends it to the kitchen, all or nothing. Platform
   * orders are already settled, so their payment is recorded here too.
   */
  async confirm(orderId: string, actorId: string) {
    const confirmedOrder = await this.prisma.$transaction(async (tx) => {
      const order = await this.ordersService.confirm(orderId, actorId, tx);

      await this.kitchenTickets.createForOrder(order, actorId, tx);

      if (isPlatformChannel(order.order_channel)) {
        await this.payment.recordPlatformPayment(order, actorId, tx);
      }

      // reload so the response carries the ticket and payment status
      return this.ordersService.findOne(orderId, tx);
    });

    // after commit, so the kitchen board never shows a rolled-back ticket
    this.kitchenTickets.notifyChange();

    return confirmedOrder;
  }

  /** Records a cashier payment and marks the order paid, all or nothing. */
  async pay(orderId: string, actorId: string, dto: CreatePaymentDTO) {
    return this.prisma.$transaction(async (tx) => {
      return this.payment.recordPayment(dto, orderId, actorId, tx);
    });
  }

  /** Validates the order exists and refunds its payment, all or nothing. */
  async refund(orderId: string, actorId: string, dto: RefundPaymentDTO) {
    return this.prisma.$transaction(async (tx) => {
      await this.ordersService.findOne(orderId, tx);

      return this.payment.refund(orderId, actorId, dto, tx);
    });
  }

  /** Applies a senior or PWD discount and lowers the amount due, all or nothing. */
  async applyDiscount(orderId: string, actorId: string, dto: ApplyDiscountDTO) {
    return this.prisma.$transaction(async (tx) => {
      return this.discount.apply(dto, orderId, actorId, tx);
    });
  }
}
