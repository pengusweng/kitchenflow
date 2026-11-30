import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsString, MaxLength, Matches } from 'class-validator';

export class CancelOrderDTO {
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  @Matches(/\S/, { message: 'Cancellation reason must not be blank.' })
  @ApiPropertyOptional({
    maxLength: 1000,
    description:
      'Required once the order has a kitchen ticket; ignored for drafts. Saved with surrounding whitespace removed.',
    example: 'Customer requested cancellation.',
  })
  cancellation_reason?: string;
}
