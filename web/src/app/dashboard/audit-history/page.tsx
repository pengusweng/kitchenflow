import RequireRole from "@/src/features/auth/components/require-role";
import { AUDIT_ROLES } from "@/src/features/auth/utils/webRoles";
import AuditHistoryPage from "@/src/features/audit-history/containers/audit-history";

// Reads ?q, ?outcome, ?action, ?from, ?to, ?entry from the URL.
export default function AuditHistory() {
  return (
    <RequireRole
      roles={AUDIT_ROLES}
      title="Audit history"
      heading="Only superadmins can view audit history"
      body="Ask a superadmin if you need to know who changed something."
    >
      <AuditHistoryPage />
    </RequireRole>
  );
}
