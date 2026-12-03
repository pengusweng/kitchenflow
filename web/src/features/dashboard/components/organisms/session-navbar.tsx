import { redirect } from "next/navigation";
import { requireViewer } from "@/src/features/auth/services/viewer";
import { WEB_ROLES } from "@/src/features/auth/utils/webRoles";
import Navbar from "./navbar";

export default async function SessionNavbar() {
  const user = await requireViewer();
  if (!WEB_ROLES.has(user.role)) redirect("/unauthorized");

  return (
    <Navbar
      user={{
        id: user.user_id,
        name: `${user.first_name} ${user.last_name}`.trim() || user.username,
        role: user.role,
        username: user.username,
      }}
    />
  );
}
