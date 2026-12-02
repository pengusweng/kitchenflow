import { Suspense } from "react";
import LoginPage from "@/src/features/auth/containers/login";
import { getSessionUser } from "@/src/features/auth/services/viewer";
import { WEB_ROLES } from "@/src/features/auth/utils/webRoles";
import { redirect } from "next/navigation";

export const instant = false;

type LoginProps = {
  searchParams: Promise<{ switchAccount?: string | string[] }>;
};

// The form renders immediately; the session check streams in behind it and only
// redirects when someone is already signed in.
export default function Login({ searchParams }: LoginProps) {
  return (
    <>
      <LoginPage />
      <Suspense fallback={null}>
        <RedirectSignedIn searchParams={searchParams} />
      </Suspense>
    </>
  );
}

async function RedirectSignedIn({ searchParams }: LoginProps) {
  if ((await searchParams).switchAccount === "1") return null;

  const user = await getSessionUser();
  if (!user) return null;

  redirect(WEB_ROLES.has(user.role) ? "/dashboard" : "/unauthorized");
}
