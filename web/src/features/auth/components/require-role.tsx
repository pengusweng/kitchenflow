import { LockKeyhole } from "lucide-react";
import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { Suspense, type ReactNode } from "react";
import { validateCookie } from "@/src/features/auth/services/auth.service";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";

type Restriction = {
  /** The page's own title, so the user still knows where they are. */
  title: string;
  /** Who may use the page, e.g. "Only superadmins can manage brands". */
  heading: string;
  /** Who to ask instead. */
  body: string;
};

export type SessionUser = NonNullable<Awaited<ReturnType<typeof validateCookie>>>;

type RequireRoleProps = Restriction & {
  /** Same roles as the page's API endpoints, so nobody lands on a page that can only say "forbidden". */
  roles: ReadonlySet<string>;
  /** The page, or a function that gets the signed-in user for pages that need it. */
  children: ReactNode | ((user: SessionUser) => ReactNode);
};

// Shown in place of a page to signed-in roles that may not use it.
export function AccessRestricted({ title, heading, body }: Restriction) {
  return (
    <section className="motion-safe:animate-page-in">
      <PageTitle>{title}</PageTitle>
      <div className="mt-6 flex max-w-xl items-start gap-4 rounded-xl border border-hairline bg-card px-5 py-5">
        <LockKeyhole aria-hidden="true" strokeWidth={1.75} className="mt-0.5 size-6 shrink-0 text-primary-ink" />
        <div className="flex flex-col gap-1.5">
          <h2 className="text-base font-semibold text-ink">{heading}</h2>
          <p className="text-sm leading-relaxed text-ink-muted">{body}</p>
        </div>
      </div>
    </section>
  );
}

async function RoleCheck({ roles, children, ...restriction }: RequireRoleProps) {
  const token = (await cookies()).get("kkfc_session")?.value;
  if (!token) redirect("/login");

  const user = await validateCookie(token);
  if (!user) redirect("/login");
  if (!roles.has(user.role)) return <AccessRestricted {...restriction} />;

  return typeof children === "function" ? children(user) : children;
}

// The role check reads the session cookie, which Cache Components only allows
// behind a Suspense boundary; the dashboard chrome renders without waiting on it.
// The same boundary covers pages that read their filters from the URL.
export default function RequireRole(props: RequireRoleProps) {
  return (
    <Suspense fallback={null}>
      <RoleCheck {...props} />
    </Suspense>
  );
}
