import { Body, Controller, Post, Req, UseGuards } from '@nestjs/common';
import { UserRole } from '@prisma/client';
import {
  Authenticated,
  type AuthenticatedRequest,
} from '../../auth/auth.guard';
import { RolesGuard } from '../../../shared/guards/roles.guard';
import { Roles } from '../../../shared/decorators/roles.decorator';
import { Audit, fromResult } from '../../../shared/audit/audit.decorator';
import { CreateOrderDocs, OrdersDocs } from '../orders/docs/orders.docs';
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
}
