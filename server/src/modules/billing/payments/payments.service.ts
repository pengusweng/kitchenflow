import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
} from '@nestjs/common';
import { PaymentsRepository, PaymentUniqueKey } from './payments.repository';
import { assertExists } from '../../../shared/assertions/assert-exists';
import { CreatePaymentDTO, RefundPaymentDTO } from './dto/payment.dto';
import {
  Order,
  OrderChannel,
  OrderStatus,
  PaymentMethod,
  PaymentStatus,
  Prisma,
} from '@prisma/client';
import { FindPaymentsDTO } from './dto/find-payments.dto';
import { assertValidPagination } from '../../../shared/assertions/assert-valid-pagination';
import { isPlatformChannel } from './payment-rules';
import { OrdersService } from '../../orders/orders/orders.service';

@Injectable()
export class PaymentsService {
  private readonly logger = new Logger(PaymentsService.name);

  constructor(
    private readonly paymentsRepository: PaymentsRepository,
    private readonly ordersService: OrdersService,
  ) {}

  async recordPayment(
    dto: CreatePaymentDTO,
    orderId: string,
    receivedByID: string,
    tx: Prisma.TransactionClient,
  ) {
    this.logger.debug(
      `Creating payment for ${orderId}, received by ${receivedByID}`,
    );

    const order = await this.ordersService.findOne(orderId, tx);

    this.assertPayable(order);
    this.assertMethodFitsChannel(dto.payment_method, order.order_channel);

    // the customer always pays the order total; only the tendered amount is entered
    const amount = order.total;

    if (dto.payment_method === PaymentMethod.CASH) {
      this.validateCashPayment(amount, dto.amount_tendered);
    } else {
      this.assertExistingPaymentReference(
        dto.payment_method,
        dto.payment_reference,
      );

      this.validateExactPayment(amount, dto.amount_tendered);
    }

    const payment = await this.paymentsRepository.create(
      dto,
      amount,
      orderId,
      receivedByID,
      tx,
    );

    await this.ordersService.markPaid(orderId, tx);

    this.logger.log(
      `Created payment ${payment.payment_id} for order ${orderId}, received by ${receivedByID}`,
    );

    return payment;
  }

  /** GrabFood and Foodpanda are settled by the platform, so confirm records the payment. */
  async recordPlatformPayment(
    order: Order,
    actorId: string,
    tx: Prisma.TransactionClient,
  ) {
    return this.recordPayment(
      {
        payment_method: PaymentMethod.PLATFORM_SETTLED,
        amount_tendered: order.total.toNumber(),
        payment_reference: order.external_order_reference ?? undefined,
      },
      order.order_id,
      actorId,
      tx,
    );
  }

  async findOne(key: PaymentUniqueKey, tx?: Prisma.TransactionClient) {
    const id = 'payment_id' in key ? key.payment_id : key.order_id;
    this.logger.debug(`Finding payment by ${JSON.stringify(key)}`);

    const payment = tx
      ? await this.paymentsRepository.findOne(key, tx)
      : await this.paymentsRepository.findOne(key);
    assertExists(payment, 'Payment', id, this.logger);

    this.logger.log(
      `Found payment ${payment.payment_id} for order ${payment.order_id}`,
    );

    return payment;
  }

  async refund(
    orderId: string,
    actorId: string,
    dto: RefundPaymentDTO,
    tx: Prisma.TransactionClient,
  ) {
    const payment = await this.findOne({ order_id: orderId }, tx);

    if (payment.refunded_at !== null) {
      this.logger.warn(`Order ${orderId} is already refunded.`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_REFUNDED',
        message: 'Order is already refunded.',
      });
    }

    const refundedPayment = await this.paymentsRepository.refund(
      orderId,
      payment.payment_id,
      actorId,
      dto.refund_reason,
      tx,
    );

    await this.ordersService.markRefunded(orderId, tx);

    this.logger.log(
      `Refunded payment for order ${refundedPayment.order_id} performed by ${actorId} on ${refundedPayment.refunded_at?.toISOString() ?? ''}`,
    );

    return refundedPayment;
  }

  async findAll(dto: FindPaymentsDTO) {
    const { page, limit, ...filters } = dto;

    this.assertValidInputDate(dto.from, dto.to, this.logger);

    const skip = (page - 1) * limit;
    assertValidPagination(skip, this.logger);

    this.logger.debug(
      `Listing all payments: skip=${skip}, take=${limit}, filters=${JSON.stringify(filters)}`,
    );

    const { payments, total, byMethod } =
      await this.paymentsRepository.findAll(dto);

    this.logger.log(
      `Listed payments with filters=${JSON.stringify(filters)}, returned=${payments.length}, total=${total}`,
    );

    return {
      data: payments,
      meta: {
        page: page,
        limit: limit,
        total,
        totalPages: Math.ceil(total / dto.limit),
        // Across every page of the filter, so supervisors can reconcile the drawer.
        summary: {
          amount: byMethod.reduce(
            (sum, group) => sum.plus(group.amount),
            new Prisma.Decimal(0),
          ),
          by_method: byMethod,
        },
      },
    };
  }

  // Customers pay after the order is confirmed, at any point until it is paid.
  private assertPayable(order: Order) {
    if (order.status === OrderStatus.DRAFT) {
      this.logger.warn(`Order ${order.order_id} is not confirmed yet`);

      throw new ConflictException({
        code: 'ORDER_NOT_CONFIRMED',
        message: 'Order must be confirmed before it is paid.',
      });
    }

    if (order.status === OrderStatus.CANCELLED) {
      this.logger.warn(`Order ${order.order_id} is cancelled`);

      throw new ConflictException({
        code: 'ORDER_CANCELLED',
        message: 'Cancelled orders cannot be paid.',
      });
    }

    if (order.status === OrderStatus.VOIDED) {
      this.logger.warn(`Order ${order.order_id} is voided`);

      throw new ConflictException({
        code: 'ORDER_VOIDED',
        message: 'Voided orders cannot be paid.',
      });
    }

    if (order.payment_status === PaymentStatus.PAID) {
      this.logger.warn(`Order ${order.order_id} is already paid`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_PAID',
        message: 'Order already has a payment record.',
      });
    }

    if (order.payment_status === PaymentStatus.REFUNDED) {
      this.logger.warn(`Order ${order.order_id} is already refunded`);

      throw new ConflictException({
        code: 'ORDER_ALREADY_REFUNDED',
        message: 'Order is already refunded.',
      });
    }
  }

  private assertMethodFitsChannel(
    paymentMethod: PaymentMethod,
    channel: OrderChannel,
  ) {
    const platformSettled = paymentMethod === PaymentMethod.PLATFORM_SETTLED;

    if (isPlatformChannel(channel) && !platformSettled) {
      throw new BadRequestException({
        code: 'PAYMENT_METHOD_NOT_ALLOWED',
        message: `${channel} orders can only be ${PaymentMethod.PLATFORM_SETTLED}.`,
      });
    }

    if (!isPlatformChannel(channel) && platformSettled) {
      throw new BadRequestException({
        code: 'PAYMENT_METHOD_NOT_ALLOWED',
        message: `Only GrabFood and Foodpanda orders can be ${PaymentMethod.PLATFORM_SETTLED}.`,
      });
    }
  }

  private validateCashPayment(amount: Prisma.Decimal, amountTendered: number) {
    if (amount.greaterThan(amountTendered)) {
      this.logger.warn(
        `Cash tendered ${amountTendered} is less than the total ${amount.toFixed(2)}.`,
      );

      throw new BadRequestException({
        code: 'INSUFFICIENT_AMOUNT_TENDERED',
        message: `Amount tendered must cover the order total of ${amount.toFixed(2)}.`,
      });
    }
  }

  private validateExactPayment(amount: Prisma.Decimal, amountTendered: number) {
    if (!amount.equals(amountTendered)) {
      this.logger.warn(
        `Tendered ${amountTendered} does not equal the total ${amount.toFixed(2)}.`,
      );

      throw new BadRequestException({
        code: 'AMOUNT_TENDERED_MISMATCH',
        message: `Amount tendered must equal the order total of ${amount.toFixed(2)} for card, e-wallet and platform-settled payments.`,
      });
    }
  }

  private assertValidInputDate(from?: string, to?: string, logger?: Logger) {
    if (from === undefined || to === undefined) {
      return;
    }

    if (from > to) {
      logger?.warn(`Invalid date range. from=${from}, to=${to}.`);

      throw new BadRequestException({
        code: 'INVALID_DATE_RANGE',
        message: 'From must be on or before to.',
      });
    }
  }

  private assertExistingPaymentReference(
    paymentMethod: PaymentMethod,
    paymentReference?: string,
  ) {
    if (!paymentReference) {
      this.logger.warn(`No payment reference found for ${paymentMethod}`);

      throw new BadRequestException({
        code: 'PAYMENT_REFERENCE_REQUIRED',
        message: `Payment reference is required for ${paymentMethod} payments.`,
      });
    }
  }
}
