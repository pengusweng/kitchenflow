import RequireRole from "@/src/features/auth/components/require-role";
import { ORDER_ROLES } from "@/src/features/auth/utils/webRoles";
import OrdersPage from "@/src/features/orders/containers/orders";

// Reads ?q, ?from, ?to, ?dates, ?payment, ?status, ?order from the URL.
export default function Orders() {
  return (
    <RequireRole
      roles={ORDER_ROLES}
      title="Orders"
      heading="Only supervisors and superadmins can view orders"
      body="Ask a supervisor if you need the details of an order."
    >
      <OrdersPage />
    </RequireRole>
  );
}
