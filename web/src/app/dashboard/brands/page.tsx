import RequireRole from "@/src/features/auth/components/require-role";
import { BRAND_ROLES } from "@/src/features/auth/utils/webRoles";
import BrandsPage from "@/src/features/brands/containers/brands";

// Reads ?q, ?status, ?brand from the URL.
export default function Brands() {
  return (
    <RequireRole
      roles={BRAND_ROLES}
      title="Brands"
      heading="Only superadmins can manage brands"
      body="Ask a superadmin if a brand needs to be added or changed."
    >
      <BrandsPage />
    </RequireRole>
  );
}
