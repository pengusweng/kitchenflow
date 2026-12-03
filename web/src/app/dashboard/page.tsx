import { Suspense } from "react";
import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import { requireViewer } from "@/src/features/auth/services/viewer";
import WorkspacePage from "@/src/features/dashboard/containers/dashboard";

const WORKSPACE_TICKET_WIDTHS = ["w-32", "w-28", "w-36", "w-24", "w-32"];
const WORKSPACE_STAGE_WIDTHS = ["w-20", "w-24", "w-28", "w-24", "w-20"];

function WorkspaceFallback() {
  return (
    <div aria-busy="true" aria-label="Loading workspace" className="mx-auto w-full max-w-7xl space-y-5">
      <p className="sr-only" role="status">
        Loading workspace…
      </p>

      {/* Header: greeting + date + refresh */}
      <div aria-hidden="true" className="flex items-end justify-between gap-4 border-b border-hairline pb-4">
        <div className="space-y-2">
          <SkeletonBar className="my-0 h-7 w-56 rounded-lg" />
          <SkeletonBar className="my-0 h-4 w-44 opacity-75" />
        </div>
        <span className="block h-11 w-28 shrink-0 rounded-lg skeleton-shimmer" />
      </div>

      {/* Summary strip: 3 metric segments */}
      <div
        aria-hidden="true"
        className="grid grid-cols-3 divide-x divide-hairline overflow-hidden rounded-xl border border-hairline bg-card"
      >
        {["w-24", "w-28", "w-20"].map((labelWidth, index) => (
          <div key={index} className="flex min-h-[72px] flex-col justify-between gap-2 px-3 py-3 sm:px-4">
            <SkeletonBar className={`my-0 h-3 opacity-75 ${labelWidth}`} />
            <SkeletonBar className="my-0 h-7 w-14 rounded-md" />
          </div>
        ))}
      </div>

      {/* Two main panels: Needs attention + Kitchen activity */}
      <div aria-hidden="true" className="grid gap-4 min-[1180px]:grid-cols-2">
        <div className="rounded-xl border border-hairline bg-card px-4 pt-3 pb-3 sm:px-5">
          <div className="flex items-center justify-between pb-2.5">
            <SkeletonBar className="my-0 h-4 w-32" />
            <SkeletonBar className="my-0 h-3.5 w-20 opacity-75" />
          </div>
          <ul className="divide-y divide-hairline">
            {WORKSPACE_TICKET_WIDTHS.map((width, index) => (
              <li
                key={index}
                className="grid grid-cols-[minmax(0,1fr)_auto_auto] items-center gap-x-3 py-2.5 sm:grid-cols-[minmax(0,1fr)_minmax(7rem,12rem)_auto]"
              >
                <div className="space-y-1.5">
                  <SkeletonBar className={`my-0 ${width}`} />
                  <SkeletonBar className="my-0 h-3 w-40 opacity-75" />
                </div>
                <span className="hidden h-1.5 w-full rounded-full skeleton-shimmer sm:block" />
                <span className="block size-8 rounded-md skeleton-shimmer" />
              </li>
            ))}
          </ul>
        </div>

        <div className="rounded-xl border border-hairline bg-card px-4 pt-3 pb-3 sm:px-5">
          <div className="space-y-1.5 pb-3">
            <div className="flex items-center justify-between">
              <SkeletonBar className="my-0 h-4 w-32" />
              <SkeletonBar className="my-0 h-3.5 w-28 opacity-75" />
            </div>
            <SkeletonBar className="my-0 h-3.5 w-16 opacity-75" />
          </div>
          <span className="mb-3 block h-2.5 w-full rounded-full skeleton-shimmer" />
          <ul className="divide-y divide-hairline">
            {WORKSPACE_STAGE_WIDTHS.map((width, index) => (
              <li key={index} className="flex min-h-10 items-center justify-between gap-3 px-2">
                <span className="flex items-center gap-2.5">
                  <span className="size-2 shrink-0 rounded-full skeleton-shimmer" />
                  <SkeletonBar className={`my-0 ${width}`} />
                </span>
                <SkeletonBar className="my-0 w-7" />
              </li>
            ))}
          </ul>
        </div>
      </div>
    </div>
  );
}

async function WorkspaceForViewer() {
  const viewer = await requireViewer();
  return <WorkspacePage userId={viewer.user_id} firstName={viewer.first_name} role={viewer.role} />;
}

export default function Workspace() {
  return (
    <Suspense fallback={<WorkspaceFallback />}>
      <WorkspaceForViewer />
    </Suspense>
  );
}
