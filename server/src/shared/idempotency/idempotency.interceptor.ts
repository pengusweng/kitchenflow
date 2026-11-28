import {
  BadRequestException,
  CallHandler,
  ExecutionContext,
  Injectable,
  Logger,
  NestInterceptor,
} from '@nestjs/common';
import type { Response } from 'express';
import { from, lastValueFrom, Observable } from 'rxjs';
import type { AuthenticatedRequest } from '../../modules/auth/auth.guard';
import { IdempotencyService } from './idempotency.service';

const IDEMPOTENCY_HEADER = 'Idempotency-Key';
const MAX_KEY_LENGTH = 255;

/**
 * Runs a request at most once per Idempotency-Key. A retry of a finished
 * request gets the saved reply instead of running the handler again. Requests
 * without the header run normally.
 */
@Injectable()
export class IdempotencyInterceptor implements NestInterceptor {
  private readonly logger = new Logger(IdempotencyInterceptor.name);

  constructor(private readonly idempotency: IdempotencyService) {}

  intercept(
    context: ExecutionContext,
    next: CallHandler<unknown>,
  ): Observable<unknown> {
    if (context.getType() !== 'http') return next.handle();
    return from(this.run(context, next));
  }

  private async run(context: ExecutionContext, next: CallHandler<unknown>) {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const response = context.switchToHttp().getResponse<Response>();

    const key = request.header(IDEMPOTENCY_HEADER)?.trim();
    if (!key) return lastValueFrom(next.handle());
    this.assertValidKey(key);

    // Guards have already run, so the session user is known.
    const userId = request.session.user.user_id;
    // The real path, not the route pattern: confirming two different orders
    // has the same pattern and an empty body, but a different path.
    const endpoint = `${request.method} ${request.path}`;

    const { replay } = await this.idempotency.claim(
      userId,
      key,
      endpoint,
      request.body,
    );

    if (replay) {
      response.status(replay.status);
      return replay.response;
    }

    try {
      const result: unknown = await lastValueFrom(next.handle());
      // Nest sets the success status before interceptors run, so this is the
      // final 200/201 (or the route's @HttpCode).
      await this.idempotency.markCompleted(
        userId,
        key,
        response.statusCode,
        result,
      );
      return result;
    } catch (error) {
      await this.markFailedQuietly(userId, key);
      // The client gets the handler's own error, never a key error.
      throw error;
    }
  }

  private assertValidKey(key: string) {
    if (key.length > MAX_KEY_LENGTH) {
      throw new BadRequestException({
        code: 'INVALID_IDEMPOTENCY_KEY',
        message: `${IDEMPOTENCY_HEADER} must be at most ${MAX_KEY_LENGTH} characters.`,
      });
    }
  }

  // Bookkeeping must not hide the handler's error, so its own failure is only logged.
  private async markFailedQuietly(userId: string, key: string) {
    try {
      await this.idempotency.markFailed(userId, key);
    } catch (error) {
      this.logger.error(
        `Could not mark idempotency key ${key} as FAILED`,
        error instanceof Error ? error.stack : String(error),
      );
    }
  }
}
