-- Full refunds only: a supervisor records the refund on the order itself,
-- next to the cancellation fields. The amount is always the payment amount.

-- AlterTable
ALTER TABLE "orders" ADD COLUMN     "refund_reason" VARCHAR(1000),
ADD COLUMN     "refunded_at" TIMESTAMP(6),
ADD COLUMN     "refunded_by_id" UUID;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_refunded_by_id_fkey" FOREIGN KEY ("refunded_by_id") REFERENCES "users"("user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
