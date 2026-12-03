import { ReactNode } from "react";
import { cn } from "cn";
import Waves from "./waves";

type PageBackgroundProps = {
  children?: ReactNode;
  className?: string;
  /** How the corner waves behave; see Waves. Static corner waves by default. */
  waves?: Parameters<typeof Waves>[0];
};

export default function PageBackground({ children, className, waves }: PageBackgroundProps) {
  return (
    <main className={cn("relative isolate flex min-h-dvh min-w-0 flex-1 items-start justify-center overflow-x-clip page-surface px-4 py-8 text-page-text sm:p-8 lg:items-center", className)}>
      <Waves {...waves} />
      {children}
    </main>
  );
}
