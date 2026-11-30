import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  ValidateNested,
} from 'class-validator';
import { CreateOrderItemDTO } from '../../order-items/dto/create-order-item.dto';
import { CreateOrderDTO } from '../../orders/dto/create-order.dto';

/** The body of POST /orders: the order plus its lines. */
export class CreateOrderRequestDTO extends CreateOrderDTO {
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => CreateOrderItemDTO)
  @ApiProperty({
    type: [CreateOrderItemDTO],
    minItems: 1,
    maxItems: 100,
    description:
      'Items from multiple active brands may share one order and ticket.',
  })
  lines: CreateOrderItemDTO[];
}
