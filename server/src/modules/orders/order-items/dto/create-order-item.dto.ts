import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayUnique,
  IsArray,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

// Blank text counts as not sent.
const trimToUndefined = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() || undefined : value;

/** One line of an order. Order-flow's CreateOrderRequestDTO sends these with the order. */
export class CreateOrderItemDTO {
  @IsUUID()
  @ApiProperty({
    format: 'uuid',
    description:
      'Available menu item in the requested brand and channel with an active menu assembly recipe.',
  })
  menu_item_id!: string;

  @IsInt()
  @Min(1)
  @Max(9999)
  @ApiProperty({ minimum: 1, maximum: 9999, type: 'integer' })
  quantity!: number;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(100)
  @ArrayUnique()
  @IsUUID('all', { each: true })
  @ApiPropertyOptional({
    type: 'array',
    items: { type: 'string', format: 'uuid' },
    maxItems: 100,
    uniqueItems: true,
    description: 'Available modifiers linked to this menu item.',
  })
  modifier_ids?: string[];

  @Transform(trimToUndefined)
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  @ApiPropertyOptional({ maxLength: 2000, description: 'Trimmed.' })
  notes?: string;
}
