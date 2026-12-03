import { Suspense } from "react";
import PageBackground from "@/src/components/layout/page-background";
import AccountSecurityProvider from "@/src/features/account-security/containers/account-security-provider";
import SessionNavbar from "@/src/features/dashboard/components/organisms/session-navbar";
import NavbarSkeleton from "@/src/features/dashboard/components/organisms/navbar-skeleton";

export const instant = false;

// Shared by every /dashboard page. Layouts stay mounted across navigations, so the
// navbar (and its collapsed state) persists and only the content area changes.
// The session read sits in its own boundary so it never holds up the page content.
// Content runs the full width beside the rail; the waves stay pinned to the viewport.
export default function DashboardLayout({ children }: LayoutProps<"/dashboard">) {
  return (
    <AccountSecurityProvider>
      <div className="flex min-h-dvh flex-1 flex-col lg:flex-row">
        <Suspense fallback={<NavbarSkeleton />}>
          <SessionNavbar />
        </Suspense>
        <PageBackground
          waves={{ animated: true, anchor: "viewport", variant: "work" }}
          className="flex-col items-stretch justify-start px-4 py-5 sm:px-6 sm:py-6 lg:items-stretch xl:px-8"
        >
          {children}
        </PageBackground>
      </div>
    </AccountSecurityProvider>
  );
}
