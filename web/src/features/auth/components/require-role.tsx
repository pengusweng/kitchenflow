import { LockKeyhole } from "lucide-react";
import { Suspense, type ReactNode } from "react";
import { TableCell, TableRow } from "@/components/ui/table";
import type { validateCookie } from "@/src/features/auth/services/auth.service";
import { requireViewer } from "@/src/features/auth/services/viewer";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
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
  /** Optional page-specific Suspense skeleton matching that route's real table and filter bar. */
  fallback?: ReactNode;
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
  const user = await requireViewer();
  if (!roles.has(user.role)) return <AccessRestricted {...restriction} />;

  return typeof children === "function" ? children(user) : children;
}

const FALLBACK_ROWS = [
  { primary: "w-36", secondary: "w-24", meta: "w-24" },
  { primary: "w-28", secondary: "w-20", meta: "w-28" },
  { primary: "w-44", secondary: "w-28", meta: "w-20" },
  { primary: "w-32", secondary: "w-24", meta: "w-24" },
];

function PageShellFallback({ title }: { title: string }) {
  return (
    <TablePageSkeleton
      title={title}
      columnCount={4}
      rows={7}
      head={
        <>
          <DataTableHead>
            <SkeletonBar className="my-0 h-3 w-20" />
          </DataTableHead>
          <DataTableHead className="hidden md:table-cell">
            <SkeletonBar className="my-0 h-3 w-24" />
          </DataTableHead>
          <DataTableHead className="w-px">
            <SkeletonBar className="my-0 h-3 w-14" />
          </DataTableHead>
          <DataTableHead className="w-px">
            <span className="sr-only">Actions</span>
          </DataTableHead>
        </>
      }
      skeletonRow={(index) => {
        const row = FALLBACK_ROWS[index % FALLBACK_ROWS.length];
        return (
          <TableRow aria-hidden="true" className="border-hairline hover:bg-transparent">
            <TableCell className="px-3 py-3 md:px-4">
              <div className="flex flex-col gap-0.5">
                <SkeletonBar className={row.primary} />
                <SkeletonBar className={`h-3 opacity-75 ${row.secondary}`} />
              </div>
            </TableCell>
            <TableCell className="hidden px-4 py-3 md:table-cell">
              <SkeletonBar className={row.meta} />
            </TableCell>
            <TableCell className="px-3 py-3 md:px-4">
              <span className="block h-6 w-20 rounded-full skeleton-shimmer" />
            </TableCell>
            <TableCell className="py-3 pr-2 pl-1">
              <span className="ml-auto block h-8 w-16 rounded-md skeleton-shimmer" />
            </TableCell>
          </TableRow>
        );
      }}
    />
  );
}

// The role check reads the session cookie, which Cache Components only allows
// behind a Suspense boundary; the dashboard chrome renders without waiting on it.
// The same boundary covers pages that read their filters from the URL.
export default function RequireRole(props: RequireRoleProps) {
  return (
    <Suspense fallback={props.fallback ?? <PageShellFallback title={props.title} />}>
      <RoleCheck {...props} />
    </Suspense>
  );
}
