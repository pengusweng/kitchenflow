-- Full refunds only: a supervisor records the refund on the payment itself.
-- The amount refunded is always the payment amount, so it is not stored.

-- AlterTable
ALTER TABLE "payments" ADD COLUMN     "refund_reason" VARCHAR(1000),
ADD COLUMN     "refunded_at" TIMESTAMP(6),
ADD COLUMN     "refunded_by_id" UUID;

-- AddForeignKey
ALTER TABLE "payments" ADD CONSTRAINT "payments_refunded_by_id_fkey" FOREIGN KEY ("refunded_by_id") REFERENCES "users"("user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
