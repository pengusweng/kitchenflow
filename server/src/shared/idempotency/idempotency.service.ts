import { ConflictException, Injectable, Logger } from '@nestjs/common';
import { IdempotencyStatus, Prisma } from '@prisma/client';
import { createHash } from 'node:crypto';
import { IdempotencyRepository } from './idempotency.repository';

/** The saved reply of a request that already finished. */
export type Replay = {
  status: number;
  response: Prisma.JsonValue;
};

@Injectable()
export class IdempotencyService {
  private readonly logger = new Logger(IdempotencyService.name);

  constructor(private readonly repository: IdempotencyRepository) {}

  /**
   * Claims the key before the handler runs. Returns the key's row id, plus the
   * saved reply when the same request already finished; with no reply, run the
   * handler and then complete or fail the key.
   */
  async claim(
    userId: string,
    key: string,
    endpoint: string,
    body: unknown,
    tx?: Prisma.TransactionClient,
  ): Promise<{ id: string; replay: Replay | null }> {
    // Never log the body: it can hold personal data such as ID numbers.
    this.logger.debug(
      `Claiming idempotency key ${key} for ${endpoint} by user ${userId}`,
    );

    const hash = this.buildHash(body);
    const row = await this.repository.findOne(userId, key, tx);

    if (!row) {
      const created = await this.create(userId, key, endpoint, hash, tx);
      this.logger.log(`Claimed new idempotency key ${key} for ${endpoint}`);
      return { id: created.idempotency_key_id, replay: null };
    }

    const expired = row.expires_at < new Date();

    const sameEndpoint = row.endpoint === endpoint;
    const sameBody = row.request_hash === hash;
    const sameRequest = sameEndpoint && sameBody;

    if (!expired && !sameRequest) {
      this.logger.warn(
        `Rejected idempotency key ${key}: first used for ${row.endpoint}, now ${endpoint} with ${sameBody ? 'the same' : 'a different'} body`,
      );

      throw new ConflictException({
        code: 'IDEMPOTENCY_KEY_REUSED',
        message: 'This key was already used for a different request.',
      });
    }

    if (!expired && row.status === IdempotencyStatus.COMPLETED) {
      this.logger.log(
        `Replaying the saved ${row.response_status} reply for idempotency key ${key}`,
      );
      return {
        id: row.idempotency_key_id,
        replay: {
          status: row.response_status ?? 200,
          response: row.response,
        },
      };
    }

    await this.restart(row.idempotency_key_id, key, endpoint, hash, tx);

    this.logger.log(
      `Restarted ${expired ? 'expired' : row.status} idempotency key ${key} for ${endpoint}`,
    );
    return { id: row.idempotency_key_id, replay: null };
  }

  async markCompleted(
    userId: string,
    key: string,
    status: number,
    result: unknown,
    tx?: Prisma.TransactionClient,
  ): Promise<void> {
    const row = await this.repository.findOne(userId, key, tx);

    if (!row) {
      this.logger.warn(
        `Idempotency key ${key} for user ${userId} no longer exists; reply not saved`,
      );

      return;
    }

    if (row.status !== IdempotencyStatus.PROCESSING) {
      this.logger.warn(
        `Idempotency key ${key} for user ${userId} is already ${row.status}; reply not saved`,
      );

      return;
    }

    const response = JSON.parse(
      JSON.stringify(result ?? null),
    ) as Prisma.InputJsonValue;

    await this.repository.markCompleted(
      row.idempotency_key_id,
      status,
      response,
    );

    this.logger.log(`Saved the ${status} reply for idempotency key ${key}`);
  }

  async markFailed(
    userId: string,
    key: string,
    tx?: Prisma.TransactionClient,
  ): Promise<void> {
    const row = await this.repository.findOne(userId, key, tx);

    if (!row) {
      this.logger.warn(
        `Idempotency key ${key} for user ${userId} no longer exists; failure not saved`,
      );

      return;
    }

    if (row.status !== IdempotencyStatus.PROCESSING) {
      this.logger.warn(
        `Idempotency key ${key} for user ${userId} is already ${row.status}; failure not saved`,
      );

      return;
    }

    await this.repository.markFailed(row.idempotency_key_id, tx);
    this.logger.log(
      `Marked idempotency key ${key} as FAILED so it can be retried`,
    );
  }

  // Two retries can both find no key; the unique key lets only one insert it.
  private async create(
    userId: string,
    key: string,
    endpoint: string,
    hash: string,
    tx?: Prisma.TransactionClient,
  ) {
    try {
      return await this.repository.claim(userId, key, endpoint, hash, tx);
    } catch (error) {
      if (this.isPrismaError(error, 'P2002')) {
        this.logger.warn(
          `Idempotency key ${key} was claimed by a simultaneous request`,
        );
        throw this.inProgress();
      }
      throw error;
    }
  }

  private async restart(
    id: string,
    key: string,
    endpoint: string,
    hash: string,
    tx?: Prisma.TransactionClient,
  ) {
    try {
      await this.repository.restart(id, endpoint, hash, tx);
    } catch (error) {
      if (this.isPrismaError(error, 'P2025')) {
        this.logger.warn(`Idempotency key ${key} is still in progress`);
        throw this.inProgress();
      }
      throw error;
    }
  }

  private buildHash(body: unknown) {
    return createHash('sha256')
      .update(JSON.stringify(body ?? null))
      .digest('hex');
  }

  private inProgress() {
    return new ConflictException({
      code: 'IDEMPOTENCY_KEY_IN_PROGRESS',
      message: 'This request is still being processed.',
    });
  }

  private isPrismaError(error: unknown, code: string) {
    return (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === code
    );
  }
}
