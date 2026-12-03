-- AlterEnum
ALTER TYPE "kitchen_ticket_statuses" ADD VALUE 'VOIDED';

-- AlterEnum
ALTER TYPE "order_statuses" ADD VALUE 'VOIDED';

-- AlterTable
ALTER TABLE "kitchen_tickets" ADD COLUMN     "voided_at" TIMESTAMP(6);

-- AlterTable
ALTER TABLE "orders" ADD COLUMN     "voided_at" TIMESTAMP(6),
ADD COLUMN     "voided_by_id" UUID;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_voided_by_id_fkey" FOREIGN KEY ("voided_by_id") REFERENCES "users"("user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;
