import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { IdempotencyStatus, Prisma } from '@prisma/client';

export const KEY_TTL_MS = 24 * 60 * 60 * 1000; // 24h
export const STALE_AFTER_MS = 60 * 1000; // 1 min

@Injectable()
export class IdempotencyRepository {
  constructor(private readonly prisma: PrismaService) {}

  async claim(
    userId: string,
    key: string,
    endpoint: string,
    hash: string,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    const expiresAt = new Date(Date.now() + KEY_TTL_MS);

    return tx.idempotencyKey.create({
      data: {
        user_id: userId,
        key: key,
        endpoint: endpoint,
        request_hash: hash,
        response_status: null,
        response: Prisma.DbNull,
        expires_at: expiresAt,
      },
    });
  }

  async findOne(
    userId: string,
    key: string,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    return tx.idempotencyKey.findUnique({
      where: {
        user_key: {
          user_id: userId,
          key: key,
        },
      },
    });
  }

  async restart(
    id: string,
    endpoint: string,
    hash: string,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    const now = new Date();
    const expiresAt = new Date(now.getTime() + KEY_TTL_MS);
    const staleBefore = new Date(now.getTime() - STALE_AFTER_MS);

    return tx.idempotencyKey.update({
      where: {
        idempotency_key_id: id,
        OR: [
          { status: IdempotencyStatus.FAILED },
          { expires_at: { lt: now } },
          {
            status: IdempotencyStatus.PROCESSING,
            modified_at: { lt: staleBefore },
          },
        ],
      },
      data: {
        status: IdempotencyStatus.PROCESSING,
        endpoint,
        request_hash: hash,
        response_status: null,
        response: Prisma.DbNull,
        expires_at: expiresAt,
        modified_at: now,
      },
    });
  }

  async markCompleted(
    idempotencyKey: string,
    status: number,
    res: Prisma.InputJsonValue,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    return tx.idempotencyKey.update({
      where: {
        idempotency_key_id: idempotencyKey,
        status: IdempotencyStatus.PROCESSING,
      },
      data: {
        status: IdempotencyStatus.COMPLETED,
        response_status: status,
        response: res,
        modified_at: new Date(),
      },
    });
  }

  async markFailed(
    idempotencyKey: string,
    tx: Prisma.TransactionClient | PrismaService = this.prisma,
  ) {
    return tx.idempotencyKey.update({
      where: {
        idempotency_key_id: idempotencyKey,
      },
      data: {
        status: IdempotencyStatus.FAILED,
        modified_at: new Date(),
      },
    });
  }

  async deleteExpired() {
    const now = new Date();

    const { count } = await this.prisma.idempotencyKey.deleteMany({
      where: { expires_at: { lt: now } },
    });

    return count;
  }
}
