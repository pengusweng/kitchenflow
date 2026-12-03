import RequireRole from "@/src/features/auth/components/require-role";
import { STAFF_ACCOUNT_ROLES } from "@/src/features/auth/utils/webRoles";
import StaffAccounts from "@/src/features/staff/containers/staff-accounts";

// Reads ?q, ?status, ?role, ?sort, ?staff from the URL.
export default function Staff() {
  return (
    <RequireRole
      roles={STAFF_ACCOUNT_ROLES}
      title="Staff accounts"
      heading="Only superadmins can manage staff accounts"
      body="Ask a superadmin if an account needs to be created, edited, or deactivated."
    >
      {(user) => <StaffAccounts currentUserId={user.user_id} />}
    </RequireRole>
  );
}
