import { ApiProperty } from '@nestjs/swagger';
import { IsString, MaxLength, Matches } from 'class-validator';

export class CancelOrderDTO {
  @ApiProperty({
    maxLength: 1000,
    description:
      'Required nonblank cancellation reason. Saved with surrounding whitespace removed.',
    example: 'Customer requested cancellation.',
  })
  @IsString()
  @MaxLength(1000)
  @Matches(/\S/, { message: 'Cancellation reason must not be blank.' })
  cancellation_reason: string;
}
