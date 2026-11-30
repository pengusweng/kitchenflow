import RequireRole from "@/src/features/auth/components/require-role";
import { KITCHEN_ROLES } from "@/src/features/auth/utils/webRoles";
import KitchenOverviewPage from "@/src/features/kitchen-overview/containers/kitchen-overview";

// Reads ?brand, ?stage, ?day, ?ticket from the URL.
export default function KitchenOverview() {
  return (
    <RequireRole
      roles={KITCHEN_ROLES}
      title="Kitchen overview"
      heading="Only supervisors, kitchen heads and superadmins can view the kitchen"
      body="Ask a kitchen head how a ticket is coming along."
    >
      <KitchenOverviewPage />
    </RequireRole>
  );
}
