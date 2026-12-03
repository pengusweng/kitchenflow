import SkeletonBar from "@/src/components/ui/atoms/skeleton-bar";
import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { COL, columnCount } from "../../utils/table-columns";
import BackLink from "../atoms/back-link";
import RecipeSkeletonRow from "../molecules/recipe-skeleton-row";

const INGREDIENT_ROWS = [
  { qty: "w-12", name: "w-36", note: "w-24" },
  { qty: "w-10", name: "w-28", note: null },
  { qty: "w-14", name: "w-40", note: "w-20" },
  { qty: "w-10", name: "w-32", note: null },
  { qty: "w-12", name: "w-24", note: null },
];

const STEP_ROWS = [
  { first: "w-full", second: "w-4/5" },
  { first: "w-11/12", second: "w-3/5" },
  { first: "w-full", second: "w-2/3" },
  { first: "w-5/6", second: null },
];

const USED_BY_ROWS = [
  { name: "w-44", code: "w-32" },
  { name: "w-36", code: "w-28" },
  { name: "w-48", code: "w-36" },
  { name: "w-40", code: "w-28" },
];

const HISTORY_ROWS = [
  { summary: "w-56", date: "w-24" },
  { summary: "w-44", date: "w-28" },
  { summary: "w-52", date: "w-24" },
];

/** Route-level Suspense fallback for /dashboard/recipes using the real table headers and skeleton rows. */
export function RecipesPageSkeleton() {
  return (
    <TablePageSkeleton
      title="Recipes"
      loadingLabel="Loading recipes…"
      actionWidth="w-32"
      filterLayout="selects"
      selectCount={2}
      columnCount={columnCount(true)}
      skeletonRow={(i) => <RecipeSkeletonRow index={i} showBrand />}
      head={
        <>
          <DataTableHead className={COL.recipe}>Recipe</DataTableHead>
          <DataTableHead className={`hidden md:table-cell ${COL.brand}`}>Brand</DataTableHead>
          <DataTableHead className={`hidden md:table-cell ${COL.version}`}>Version</DataTableHead>
          <DataTableHead className={`hidden lg:table-cell ${COL.updated}`}>Updated</DataTableHead>
          <DataTableHead className={`w-px ${COL.status}`}>Status</DataTableHead>
          <DataTableHead className={`w-px ${COL.view}`}>
            <span className="sr-only">Actions</span>
          </DataTableHead>
        </>
      }
    />
  );
}

/** Content-shaped skeleton for the Ingredients panel while its list loads. */
export function IngredientListSkeleton({ label = "Loading ingredients…" }: { label?: string }) {
  return (
    <div aria-busy="true">
      {label ? (
        <p className="sr-only" role="status">
          {label}
        </p>
      ) : null}
      <ul aria-hidden="true">
        {INGREDIENT_ROWS.map((row, index) => (
          <li
            key={index}
            className="grid grid-cols-[5.5rem_minmax(0,1fr)] items-baseline gap-x-4 border-t border-hairline py-2.5 first:border-t-0"
          >
            <SkeletonBar className={`ml-auto ${row.qty}`} />
            <div className="min-w-0 space-y-1">
              <SkeletonBar className={row.name} />
              {row.note ? <SkeletonBar className={`h-3 opacity-75 ${row.note}`} /> : null}
            </div>
          </li>
        ))}
      </ul>
    </div>
  );
}

/** Content-shaped skeleton for the Steps panel while its list loads. */
export function StepListSkeleton({ label = "Loading steps…" }: { label?: string }) {
  return (
    <div aria-busy="true">
      {label ? (
        <p className="sr-only" role="status">
          {label}
        </p>
      ) : null}
      <ol aria-hidden="true" className="py-1.5">
        {STEP_ROWS.map((row, index) => (
          <li key={index} className="grid grid-cols-[1.75rem_minmax(0,1fr)] items-start gap-x-3 py-2.5">
            <span className="inline-block size-6 rounded-full skeleton-shimmer" />
            <div className="max-w-[65ch] space-y-1.5 pt-0.5">
              <SkeletonBar className={row.first} />
              {row.second ? <SkeletonBar className={`opacity-75 ${row.second}`} /> : null}
            </div>
          </li>
        ))}
      </ol>
    </div>
  );
}

/** Content-shaped skeleton for the Used By panel while linked menu items load. */
export function UsedByListSkeleton({ label = "Loading menu items…" }: { label?: string }) {
  return (
    <div aria-busy="true">
      {label ? (
        <p className="sr-only" role="status">
          {label}
        </p>
      ) : null}
      <ul aria-hidden="true">
        {USED_BY_ROWS.map((row, index) => (
          <li
            key={index}
            className="flex items-center justify-between gap-3 border-t border-hairline py-2.5 first:border-t-0"
          >
            <div className="min-w-0 space-y-1">
              <SkeletonBar className={row.name} />
              <SkeletonBar className={`h-3 opacity-75 ${row.code}`} />
            </div>
          </li>
        ))}
      </ul>
    </div>
  );
}

/** Content-shaped skeleton for the History panel while saved versions load. */
export function RecipeHistorySkeleton({ label = "Loading history…" }: { label?: string }) {
  return (
    <div aria-busy="true">
      {label ? (
        <p className="sr-only" role="status">
          {label}
        </p>
      ) : null}
      <ol aria-hidden="true">
        {HISTORY_ROWS.map((row, index) => (
          <li
            key={index}
            className="grid grid-cols-[2.25rem_minmax(0,1fr)_1rem] items-start gap-x-2 border-t border-hairline py-3 first:border-t-0"
          >
            <SkeletonBar className="w-7" />
            <div className="min-w-0 space-y-1">
              <SkeletonBar className={row.summary} />
              <SkeletonBar className={`h-3 opacity-75 ${row.date}`} />
            </div>
            <span className="mt-1 size-4 rounded-sm skeleton-shimmer opacity-75" />
          </li>
        ))}
      </ol>
    </div>
  );
}

/** Full recipe detail page skeleton (used by both Suspense fallback and initial recipe fetch). */
export function RecipeDetailSkeleton({
  canSeeNotes = true,
  canManage = true,
}: {
  canSeeNotes?: boolean;
  canManage?: boolean;
}) {
  return (
    <section aria-busy="true" aria-label="Loading recipe">
      <BackLink />
      <p className="sr-only" role="status">
        Loading recipe…
      </p>

      <header aria-hidden="true" className="mt-2 flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
        <div className="min-w-0 space-y-2">
          <span className="block h-8 w-56 rounded-lg skeleton-shimmer sm:w-72" />
          <div className="flex flex-wrap items-center gap-x-3 gap-y-1.5">
            <SkeletonBar className="w-32" />
            <SkeletonBar className="w-28" />
            <SkeletonBar className="w-16" />
            <SkeletonBar className="w-28" />
          </div>
        </div>
        {canManage ? (
          <div className="flex shrink-0 gap-2">
            <span className="block h-10 w-28 rounded-lg skeleton-shimmer" />
            <span className="block h-10 w-24 rounded-lg skeleton-shimmer" />
          </div>
        ) : null}
      </header>

      <div aria-hidden="true" className="mt-5 flex gap-4 border-b border-hairline pb-2.5">
        <SkeletonBar className="w-16" />
        <SkeletonBar className="w-20 opacity-75" />
        {canManage ? <SkeletonBar className="w-16 opacity-75" /> : null}
      </div>

      <div className="mt-5 grid gap-4">
        <div className="grid divide-y divide-hairline rounded-xl border border-hairline bg-card lg:grid-cols-[minmax(18rem,26rem)_minmax(0,1fr)] lg:divide-x lg:divide-y-0">
          <div className="px-4 pt-4 pb-2 md:px-5">
            <p aria-hidden="true" className="pb-1 font-semibold text-ink">
              Ingredients
            </p>
            <IngredientListSkeleton label="" />
          </div>
          <div className="px-4 pt-4 pb-2 md:px-6">
            <p aria-hidden="true" className="pb-1 font-semibold text-ink">
              Steps
            </p>
            <StepListSkeleton label="" />
          </div>
        </div>

        {canSeeNotes ? (
          <div aria-hidden="true" className="rounded-xl border border-hairline bg-card">
            <div className="flex items-center justify-between border-b border-hairline px-4 py-3 md:px-5">
              <SkeletonBar className="w-36" />
              <span className="block h-5 w-24 rounded-full skeleton-shimmer opacity-75" />
            </div>
            <div className="space-y-2 px-4 py-4 md:px-5">
              <SkeletonBar className="w-full max-w-xl" />
              <SkeletonBar className="w-2/3 max-w-md opacity-75" />
            </div>
          </div>
        ) : null}
      </div>
    </section>
  );
}

/** Form body skeleton matching RecipeForm's Details, Ingredients + Steps, and Notes cards. */
export function RecipeFormSkeleton({
  title,
  bare = false,
  label = "Loading recipe…",
}: {
  title?: string;
  /** Omit the outer section/header when rendered inside EditRecipe or NewRecipe's own shell. */
  bare?: boolean;
  label?: string;
}) {
  const body = (
    <div aria-busy="true" className="mt-6 grid gap-4">
      <p className="sr-only" role="status">
        {label}
      </p>

      {/* Details card */}
      <div aria-hidden="true" className="rounded-xl border border-hairline bg-card">
        <div className="border-b border-hairline px-4 py-3 md:px-5">
          <SkeletonBar className="w-20" />
        </div>
        <div className="grid gap-4 px-4 py-4 sm:grid-cols-2 md:px-5">
          <div className="space-y-2 sm:col-span-2">
            <SkeletonBar className="w-16 opacity-75" />
            <span className="block h-10 w-full max-w-sm rounded-lg skeleton-shimmer" />
          </div>
          <div className="space-y-2">
            <SkeletonBar className="w-24 opacity-75" />
            <span className="block h-10 w-full rounded-lg skeleton-shimmer" />
          </div>
          <div className="space-y-2">
            <SkeletonBar className="w-20 opacity-75" />
            <span className="block h-10 w-full rounded-lg skeleton-shimmer" />
          </div>
        </div>
      </div>

      {/* Ingredients + Steps cards */}
      <div aria-hidden="true" className="grid gap-4 lg:grid-cols-[minmax(18rem,26rem)_minmax(0,1fr)]">
        <div className="rounded-xl border border-hairline bg-card">
          <div className="border-b border-hairline px-4 py-3 md:px-5">
            <SkeletonBar className="w-24" />
          </div>
          <div className="space-y-3 px-4 py-4 md:px-5">
            {[0, 1, 2].map((i) => (
              <div key={i} className="grid grid-cols-[5rem_5.5rem_minmax(0,1fr)] gap-2">
                <span className="block h-10 rounded-lg skeleton-shimmer" />
                <span className="block h-10 rounded-lg skeleton-shimmer" />
                <span className="block h-10 rounded-lg skeleton-shimmer" />
              </div>
            ))}
          </div>
        </div>

        <div className="rounded-xl border border-hairline bg-card">
          <div className="border-b border-hairline px-4 py-3 md:px-5">
            <SkeletonBar className="w-16" />
          </div>
          <div className="space-y-3 px-4 py-4 md:px-5">
            {[0, 1, 2].map((i) => (
              <div key={i} className="flex items-start gap-3">
                <span className="mt-2 size-6 shrink-0 rounded-full skeleton-shimmer" />
                <span className="block h-16 flex-1 rounded-lg skeleton-shimmer" />
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Action footer */}
      <div aria-hidden="true" className="flex items-center justify-end gap-2 pt-2">
        <span className="block h-10 w-24 rounded-lg skeleton-shimmer opacity-75" />
        <span className="block h-10 w-32 rounded-lg skeleton-shimmer" />
      </div>
    </div>
  );

  if (bare) return body;

  return (
    <section aria-busy="true" aria-label={label}>
      <BackLink />
      <div className="mt-2">
        <PageTitle>{title ?? "Recipe"}</PageTitle>
      </div>
      {body}
    </section>
  );
}
