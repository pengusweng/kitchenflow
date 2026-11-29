import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import { OrdersService } from '../orders/orders.service';
import { OrderItemsService } from '../order-items/order-items.service';
import { PaymentsService } from '../../billing/payments/payments.service';
import { DiscountsService } from '../../billing/discounts/discounts.service';

@Injectable()
export class OrderFlowService {
  private readonly logger = new Logger(OrderFlowService.name);
  constructor(
    private readonly prisma: PrismaService,
    private readonly ordersService: OrdersService,
    private readonly orderItems: OrderItemsService,
    private readonly payment: PaymentsService,
    private readonly discount: DiscountsService,
  ) {}

  /**
   * TODO confirm(orderId, actorId), lahat sa iisang this.prisma.$transaction:
   *
   * 1. ordersService.confirm(orderId, actorId, tx)
   *    - state change muna: chine-check kung DRAFT, tapos nila-lock yung row
   *      para maghintay yung pangalawang confirm.
   * 2. i-reprice yung lines galing sa current menu, tas i-save yung snapshots
   *    sa order items (orderItems.snapshots + saveSnapshots).
   * 3. i-compute yung subtotal galing sa snapshots na kaka-save lang (hindi sa
   *    draft prices), tas i-save yung subtotal at total (ordersService.setTotals).
   * 4. kitchen ticket: generate muna yung ticket number, tas gawa ng ticket.
   * 5. kung platform order (GRABFOOD/FOODPANDA): gawa muna ng payment, TAPOS
   *    i-mark as paid yung order (sabay sa recordPlatformPayment).
   * 6. i-reload yung order with details (ticket, totals, payment) tas i-return.
   *
   * Pagkatapos ng commit, sa labas ng transaction:
   * 7. kitchenTicketChanges.notify() para mag-refresh yung kitchen board.
   *
   * Kulang pa: setTotals sa orders (subtotal + total), at ilipat yung ticket
   * number/ticket sa kitchen at yung platform payment sa payments.
   */
}
