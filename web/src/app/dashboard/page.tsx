import { Suspense } from "react";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import { requireViewer } from "@/src/features/auth/services/viewer";
import WorkspacePage from "@/src/features/dashboard/containers/dashboard";

function WorkspaceFallback() {
  return (
    <div aria-busy="true" aria-label="Loading workspace" className="mx-auto w-full max-w-7xl space-y-5">
      <div className="flex items-end justify-between border-b border-hairline pb-4">
        <div className="space-y-2">
          <SkeletonBar className="h-8 w-56" />
          <SkeletonBar className="h-4 w-44" />
        </div>
        <SkeletonBar className="h-11 w-28 rounded-lg" />
      </div>
      <div className="grid grid-cols-3 divide-x divide-hairline overflow-hidden rounded-xl border border-hairline bg-card">
        <div className="min-h-[72px] p-4"><SkeletonBar className="h-10 w-24" /></div>
        <div className="min-h-[72px] p-4"><SkeletonBar className="h-10 w-24" /></div>
        <div className="min-h-[72px] p-4"><SkeletonBar className="h-10 w-24" /></div>
      </div>
      <div className="grid gap-4 min-[1180px]:grid-cols-2">
        <div className="h-72 rounded-xl border border-hairline bg-card p-5"><SkeletonBar className="h-full w-full" /></div>
        <div className="h-72 rounded-xl border border-hairline bg-card p-5"><SkeletonBar className="h-full w-full" /></div>
      </div>
    </div>
  );
}

async function WorkspaceForViewer() {
  const viewer = await requireViewer();
  return <WorkspacePage firstName={viewer.first_name} role={viewer.role} />;
}

export default function Workspace() {
  return (
    <Suspense fallback={<WorkspaceFallback />}>
      <WorkspaceForViewer />
    </Suspense>
  );
}
