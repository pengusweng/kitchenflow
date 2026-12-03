import RequireRole from "@/src/features/auth/components/require-role";
import { MODIFIER_ROLES } from "@/src/features/auth/utils/webRoles";
import ModifiersPage from "@/src/features/modifiers/containers/modifiers";

// Reads ?q, ?brand, ?status, ?modifier from the URL.
export default function Modifiers() {
  return (
    <RequireRole
      roles={MODIFIER_ROLES}
      title="Modifiers"
      heading="Only superadmins and recipe managers can manage modifiers"
      body="Ask a recipe manager if a modifier needs to be added or renamed."
    >
      <ModifiersPage />
    </RequireRole>
  );
}
