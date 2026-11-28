import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsEnum, IsOptional, IsString, MaxLength } from 'class-validator';
import { OrderChannel } from '@prisma/client';

// Blank text counts as not sent.
const trimToUndefined = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() || undefined : value;

/** The order row itself. Its lines are added by order-flow's CreateOrderRequestDTO. */
export class CreateOrderDTO {
  @IsEnum(OrderChannel, {
    message: `Order channel must be one of: ${Object.values(OrderChannel).join(', ')}.`,
  })
  @ApiProperty({ enum: OrderChannel })
  order_channel: OrderChannel;

  @Transform(trimToUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(255)
  @ApiPropertyOptional({
    maxLength: 255,
    description:
      'Required for GRABFOOD/FOODPANDA; not allowed for other channels. Trimmed.',
  })
  merchant_store_reference?: string;

  @Transform(trimToUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(255)
  @ApiPropertyOptional({
    maxLength: 255,
    description:
      'Required for GRABFOOD/FOODPANDA; not allowed for other channels. Trimmed.',
  })
  external_order_reference?: string;

  @Transform(trimToUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(50)
  @ApiPropertyOptional({
    maxLength: 50,
    description: 'Required for DINE_IN. Trimmed.',
  })
  table_reference?: string;

  @Transform(trimToUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  @ApiPropertyOptional({ maxLength: 2000, description: 'Trimmed.' })
  notes?: string;
}
