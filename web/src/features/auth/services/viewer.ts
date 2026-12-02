import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { cache } from "react";
import { validateCookie } from "./auth.service";

/**
 * Memoized per-request session lookup so layout (SessionNavbar) and page
 * guards (RequireRole / requireViewer) share a single /api/auth/me call.
 */
export const getSessionUser = cache(async () => {
  const token = (await cookies()).get("kkfc_session")?.value;
  if (!token) return null;

  return validateCookie(token);
});

/**
 * The signed-in user, for server components that change what they render by role.
 * Sends anyone without a valid session to /login. Reads the request's cookies, so
 * under Cache Components the caller must sit inside a Suspense boundary.
 */
export async function requireViewer() {
  const user = await getSessionUser();
  if (!user) redirect("/login");

  return user;
}
