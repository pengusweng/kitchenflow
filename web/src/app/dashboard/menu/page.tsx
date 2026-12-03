import { Suspense } from "react";
import { requireViewer } from "@/src/features/auth/services/viewer";
import { MENU_MANAGER_ROLES } from "@/src/features/auth/utils/webRoles";
import { MenuPageSkeleton } from "@/src/features/menu/components/organisms/menu-skeletons";
import MenuPage from "@/src/features/menu/containers/menu";

// The role check reads the session cookie, and the page reads the brand from
// the URL (useSearchParams); both need a Suspense boundary.
export default function Menu() {
  return (
    <Suspense fallback={<MenuPageSkeleton />}>
      <MenuForRole />
    </Suspense>
  );
}

// Every dashboard role can switch availability; only some can change the menu itself.
async function MenuForRole() {
  const user = await requireViewer();

  return <MenuPage canManage={MENU_MANAGER_ROLES.has(user.role)} />;
}
