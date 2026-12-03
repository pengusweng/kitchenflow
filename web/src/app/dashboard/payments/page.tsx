import RequireRole from "@/src/features/auth/components/require-role";
import { PAYMENT_ROLES } from "@/src/features/auth/utils/webRoles";
import PaymentsPage from "@/src/features/payments/containers/payments";

// Reads ?q, ?method, ?status, ?from, ?to, ?dates, ?sort, ?payment from the URL.
export default function Payments() {
  return (
    <RequireRole
      roles={PAYMENT_ROLES}
      title="Payments"
      heading="Only supervisors and superadmins can view payments"
      body="Ask a supervisor if you need the details of a payment."
    >
      <PaymentsPage />
    </RequireRole>
  );
}
