import { UseInterceptors } from '@nestjs/common';
import { IdempotencyInterceptor } from './idempotency.interceptor';

/**
 * Lets clients retry this endpoint safely with an Idempotency-Key header: a
 * repeated key returns the saved reply instead of running the handler again.
 */
export const Idempotent = () => UseInterceptors(IdempotencyInterceptor);
