import type { ReactNode } from "react";
import PageBackground from "@/src/components/layout/page-background";

// The login's large, quicker waves. The dashboard runs the same artwork slower
// (see the dashboard layout), so the two screens read as one product.
export default function LoginBackground({ children }: { children: ReactNode }) {
  return (
    <div
      data-login-background
      className="flex min-w-0 flex-1 [&>main]:min-h-0 [&>main]:overflow-clip [&>main]:pt-10 sm:[&>main]:pt-16 lg:[&>main]:min-h-dvh lg:[&>main]:pt-8"
    >
      <PageBackground waves={{ animated: true, variant: "login" }}>{children}</PageBackground>
    </div>
  );
}
