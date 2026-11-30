-- Brings two older schema changes into the migrations.

-- Kitchen progress (checking, rework, ready) is tracked on the kitchen ticket;
-- the order itself only records that it is being prepared. Compared as text
-- so a database whose enum already lacks these values still migrates.
BEGIN;
UPDATE "orders"
SET "status" = 'PREPARING'
WHERE "status"::text IN ('REWORKING', 'CHECKING', 'READY');

-- AlterEnum
CREATE TYPE "order_statuses_new" AS ENUM ('DRAFT', 'CONFIRMED', 'PREPARING', 'COMPLETED', 'CANCELLED');
ALTER TABLE "orders" ALTER COLUMN "status" DROP DEFAULT;
ALTER TABLE "orders" ALTER COLUMN "status" TYPE "order_statuses_new" USING ("status"::text::"order_statuses_new");
ALTER TYPE "order_statuses" RENAME TO "order_statuses_old";
ALTER TYPE "order_statuses_new" RENAME TO "order_statuses";
DROP TYPE "order_statuses_old";
ALTER TABLE "orders" ALTER COLUMN "status" SET DEFAULT 'DRAFT';
COMMIT;

-- AlterTable
-- The API already limits usernames to 16 characters. A longer existing
-- username stops this migration instead of being cut short.
ALTER TABLE "users" ALTER COLUMN "username" SET DATA TYPE VARCHAR(16);
