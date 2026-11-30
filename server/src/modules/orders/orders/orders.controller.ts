import { OrdersDocs, FindOneOrderDocs } from './docs/orders.docs';
import {
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  UseGuards,
} from '@nestjs/common';
import { UserRole } from '@prisma/client';
import { Authenticated } from '../../auth/auth.guard';
import { RolesGuard } from '../../../shared/guards/roles.guard';
import { Roles } from '../../../shared/decorators/roles.decorator';
import { OrdersService } from './orders.service';

@Controller('orders')
@OrdersDocs()
@UseGuards(Authenticated, RolesGuard)
@Roles(UserRole.SUPERVISOR, UserRole.CASHIER_STAFF, UserRole.SUPERADMIN)
export class OrdersController {
  constructor(private readonly orders: OrdersService) {}

  @FindOneOrderDocs()
  @Get(':orderId')
  @Roles(
    UserRole.CASHIER_STAFF,
    UserRole.SUPERVISOR,
    UserRole.SUPERADMIN,
    UserRole.KITCHEN_HEAD,
    UserRole.KITCHEN_STAFF,
  )
  findOne(@Param('orderId', ParseUUIDPipe) orderId: string) {
    return this.orders.findOne(orderId);
  }
}
