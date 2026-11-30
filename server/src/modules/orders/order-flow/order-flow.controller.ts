import {
  Body,
  Controller,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { UserRole } from '@prisma/client';
import {
  Authenticated,
  type AuthenticatedRequest,
} from '../../auth/auth.guard';
import { RolesGuard } from '../../../shared/guards/roles.guard';
import { Roles } from '../../../shared/decorators/roles.decorator';
import {
  Audit,
  fromParam,
  fromResult,
} from '../../../shared/audit/audit.decorator';
import {
  CancelOrderDocs,
  ConfirmOrderDocs,
  CreateOrderDocs,
  OrdersDocs,
} from '../orders/docs/orders.docs';
import { CancelOrderDTO } from '../orders/dto/order.dto';
import { CreateOrderRequestDTO } from './dto/create-order-request.dto';
import { OrderFlowService } from './order-flow.service';

@Controller('orders')
@OrdersDocs()
@UseGuards(Authenticated, RolesGuard)
@Roles(UserRole.SUPERVISOR, UserRole.CASHIER_STAFF, UserRole.SUPERADMIN)
export class OrderFlowController {
  constructor(private readonly orderFlow: OrderFlowService) {}

  @CreateOrderDocs()
  @Post()
  @Audit({
    action: 'ORDER_CREATED',
    snapshot: 'create',
    entity: 'orders',
    id: fromResult('order_id'),
  })
  create(@Body() dto: CreateOrderRequestDTO, @Req() req: AuthenticatedRequest) {
    return this.orderFlow.create(req.session.user.user_id, dto);
  }

  @ConfirmOrderDocs()
  @Post(':orderId/confirm')
  @Audit({
    action: 'ORDER_CONFIRMED',
    snapshot: 'update',
    entity: 'orders',
    id: fromParam('orderId'),
  })
  @HttpCode(200)
  confirm(
    @Param('orderId', ParseUUIDPipe) orderId: string,
    @Req() req: AuthenticatedRequest,
  ) {
    return this.orderFlow.confirm(orderId, req.session.user.user_id);
  }

  @CancelOrderDocs()
  @Post(':orderId/cancel')
  @Roles(UserRole.SUPERVISOR, UserRole.SUPERADMIN)
  @Audit({
    action: 'ORDER_CANCELLED',
    snapshot: 'update',
    entity: 'orders',
    id: fromParam('orderId'),
  })
  @HttpCode(200)
  cancel(
    @Param('orderId', ParseUUIDPipe) orderId: string,
    @Body() dto: CancelOrderDTO,
    @Req() req: AuthenticatedRequest,
  ) {
    return this.orderFlow.cancel(orderId, req.session.user.user_id, dto);
  }
}
