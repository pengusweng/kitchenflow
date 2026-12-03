import { Suspense } from "react";
import { redirect } from "next/navigation";
import UnauthorizedPage from "@/src/features/auth/containers/unauthorized";
import { requireViewer } from "@/src/features/auth/services/viewer";
import { WEB_ROLES } from "@/src/features/auth/utils/webRoles";
import type { Metadata } from "next";

export const instant = false;

export const metadata: Metadata = {
  title: "Access restricted | KitchenFlow",
};

// The page renders immediately; the session check streams in behind it and
// redirects anyone who shouldn't be here.
export default function Unauthorized() {
  return (
    <>
      <UnauthorizedPage />
      <Suspense fallback={null}>
        <CheckAccess />
      </Suspense>
    </>
  );
}

async function CheckAccess() {
  const user = await requireViewer();
  if (WEB_ROLES.has(user.role)) redirect("/dashboard");

  return null;
}
