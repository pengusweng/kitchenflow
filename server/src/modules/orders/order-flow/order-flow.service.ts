import { BadRequestException, Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import { OrdersService } from '../orders/orders.service';
import { OrderItemsService } from '../order-items/order-items.service';
import { PaymentsService } from '../../billing/payments/payments.service';
import { DiscountsService } from '../../billing/discounts/discounts.service';
import { CreateOrderRequestDTO } from './dto/create-order-request.dto';
import { CancelOrderDTO } from '../orders/dto/order.dto';
import { KitchenTicketService } from '../../kitchen/kitchen-ticket/kitchen-ticket.service';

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
      const ticket = order.kitchen_tickets_order;

      if (!ticket) {
        return this.ordersService.cancelDraft(orderId, actorId, tx);
      }

      if (!dto.cancellation_reason) {
        this.logger.warn(`Order ${orderId} has a ticket but no cancel reason.`);

        throw new BadRequestException({
          code: 'CANCELLATION_REASON_REQUIRED',
          message: 'A reason is required to cancel an order with a ticket.',
        });
      }

      await this.kitchenTickets.cancel(ticket.kitchen_ticket_id, tx);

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

  /**
   * TODO confirm(orderId, actorId), lahat sa iisang this.prisma.$transaction:
   *
   * 1. ordersService.confirm(orderId, actorId, tx)
   *    - state change muna: chine-check kung DRAFT, tapos nila-lock yung row
   *      para maghintay yung pangalawang confirm.
   * 2-3. wala na: sa create na naka-freeze yung prices, subtotal at total.
   * 4. kitchen ticket: generate muna yung ticket number, tas gawa ng ticket.
   * 5. kung platform order (GRABFOOD/FOODPANDA): gawa muna ng payment, TAPOS
   *    i-mark as paid yung order (sabay sa recordPlatformPayment).
   * 6. i-reload yung order with details (ticket, totals, payment) tas i-return.
   *
   * Pagkatapos ng commit, sa labas ng transaction:
   * 7. kitchenTicketChanges.notify() para mag-refresh yung kitchen board.
   *
   * Kulang pa: ilipat yung ticket number/ticket sa kitchen at yung platform
   * payment sa payments.
   */
}
