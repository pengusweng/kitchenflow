-- Retire the INVENTORY_STAFF role, already gone from schema.prisma.
-- Existing inventory staff become kitchen staff, the closest role: both could
-- change menu availability, so they keep that access.
BEGIN;

CREATE TYPE "user_roles_new" AS ENUM (
  'SUPERADMIN', 'RECIPE_MANAGER', 'SUPERVISOR',
  'KITCHEN_HEAD', 'KITCHEN_STAFF', 'CASHIER_STAFF'
);

ALTER TABLE "users" ALTER COLUMN "role" TYPE "user_roles_new"
USING (CASE "role"::text
  WHEN 'INVENTORY_STAFF' THEN 'KITCHEN_STAFF'
  ELSE "role"::text
END)::"user_roles_new";

DROP TYPE "user_roles";
ALTER TYPE "user_roles_new" RENAME TO "user_roles";

COMMIT;
