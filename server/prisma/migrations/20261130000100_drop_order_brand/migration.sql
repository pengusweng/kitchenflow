-- Orders no longer belong to a brand: one item list may mix brands, and every
-- order shares one ORD- number sequence per Asia/Manila date.

-- IF EXISTS / IF NOT EXISTS: a database once synced with `prisma db push`
-- may already lack some of these objects or have the new ones.

-- DropForeignKey
ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "orders_brand_id_fkey";
ALTER TABLE "order_daily_counters" DROP CONSTRAINT IF EXISTS "order_daily_counters_brand_id_fkey";

-- DropIndex
-- Dropped before renumbering so the per-brand key cannot reject a row midway.
DROP INDEX IF EXISTS "orders_brand_id_created_at_idx";
DROP INDEX IF EXISTS "orders_brand_id_order_date_order_number_key";

-- Merge each date's per-brand numbers into one sequence, oldest first.
-- order_code is left as it was so printed receipts and tickets still match.
UPDATE "orders" AS o
SET "order_number" = numbered."order_number"
FROM (
  SELECT
    "order_id",
    ROW_NUMBER() OVER (
      PARTITION BY "order_date"
      ORDER BY "created_at", "order_id"
    ) AS "order_number"
  FROM "orders"
) AS numbered
WHERE o."order_id" = numbered."order_id";

-- One counter per date, continuing after that date's last order.
DELETE FROM "order_daily_counters";

ALTER TABLE "order_daily_counters" DROP CONSTRAINT "order_daily_counters_pkey",
DROP COLUMN IF EXISTS "brand_id",
ADD CONSTRAINT "order_daily_counters_pkey" PRIMARY KEY ("order_date");

INSERT INTO "order_daily_counters" ("order_date", "last_number")
SELECT "order_date", MAX("order_number")
FROM "orders"
GROUP BY "order_date";

-- AlterTable
-- create_request_hash was the client order-UUID replay check, which is gone.
ALTER TABLE "orders" DROP COLUMN IF EXISTS "brand_id",
DROP COLUMN IF EXISTS "create_request_hash";

-- CreateIndex
CREATE INDEX IF NOT EXISTS "orders_created_at_idx" ON "orders"("created_at");

-- CreateIndex
CREATE UNIQUE INDEX IF NOT EXISTS "orders_order_date_order_number_key" ON "orders"("order_date", "order_number");
