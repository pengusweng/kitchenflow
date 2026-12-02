import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  IsEnum,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { PaymentMethod } from '@prisma/client';

export class CreatePaymentDTO {
  @IsEnum(PaymentMethod, {
    message: `Payment method must be one of: ${Object.values(PaymentMethod).join(', ')}.`,
  })
  @ApiProperty({
    enum: PaymentMethod,
    description:
      'CASH, E_WALLET, CARD or PLATFORM_SETTLED. PLATFORM_SETTLED is only for GrabFood/Foodpanda orders.',
  })
  payment_method!: PaymentMethod;

  @IsNumber(
    { maxDecimalPlaces: 2 },
    {
      message:
        'Amount tendered must be a number with at most 2 decimal places.',
    },
  )
  @Min(0.01, { message: 'Amount tendered must be greater than zero.' })
  @Max(9999999999.99, {
    message: 'Amount tendered must not exceed 9999999999.99.',
  })
  @ApiProperty({
    minimum: 0.01,
    maximum: 9999999999.99,
    multipleOf: 0.01,
    description:
      'Amount handed over by the customer, in PHP. The amount paid is always the order total. Cash must cover the total, and the change is amount_tendered minus the total; card and e-wallet must equal the total.',
    example: 300,
  })
  amount_tendered!: number;

  @IsOptional()
  @IsString()
  @MaxLength(255)
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() || undefined : value,
  )
  @ApiPropertyOptional({
    maxLength: 255,
    description: 'E-wallet or card reference number. Trimmed.',
  })
  payment_reference?: string;
}

export class RefundPaymentDTO {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty({ message: 'Refund reason must not be blank.' })
  @MaxLength(1000)
  @ApiProperty({
    maxLength: 1000,
    description: 'Reason for the refund. Trimmed.',
    example: 'Wrong order served.',
  })
  refund_reason!: string;
}
