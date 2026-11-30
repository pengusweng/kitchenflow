import {
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Query,
  UseGuards,
} from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Authenticated } from '../../auth/auth.guard';
import { RolesGuard } from '../../../shared/guards/roles.guard';
import { Roles } from '../../../shared/decorators/roles.decorator';
import {
  FindAllPaymentsDocs,
  FindOnePaymentDocs,
  FindPaymentByOrderDocs,
  PaymentsDocs,
} from './docs/payments.docs';
import { PaymentsService } from './payments.service';
import { FindPaymentsDTO } from './dto/find-payments.dto';

/** Payment lookups. Recording a payment goes through POST /orders/:orderId/payment. */
@Controller('payments')
@PaymentsDocs()
@UseGuards(Authenticated, RolesGuard)
@Roles(UserRole.SUPERVISOR, UserRole.SUPERADMIN)
export class PaymentsController {
  constructor(private readonly payments: PaymentsService) {}

  @Get()
  @FindAllPaymentsDocs()
  findAll(@Query() query: FindPaymentsDTO) {
    return this.payments.findAll(query);
  }

  @Get('order/:id')
  @FindPaymentByOrderDocs()
  findByOrder(@Param('id', ParseUUIDPipe) orderId: string) {
    return this.payments.findOne({ order_id: orderId });
  }

  @Get(':id')
  @FindOnePaymentDocs()
  findOne(@Param('id', ParseUUIDPipe) paymentId: string) {
    return this.payments.findOne({ payment_id: paymentId });
  }
}
