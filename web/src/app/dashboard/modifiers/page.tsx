import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import RequireRole from "@/src/features/auth/components/require-role";
import { MODIFIER_ROLES } from "@/src/features/auth/utils/webRoles";
import ModifierSkeletonRow from "@/src/features/modifiers/components/molecules/modifier-skeleton-row";
import ModifiersPage from "@/src/features/modifiers/containers/modifiers";
import { COL, COLUMN_COUNT } from "@/src/features/modifiers/utils/table-columns";

// Reads ?q, ?brand, ?status, ?modifier from the URL.
export default function Modifiers() {
  return (
    <RequireRole
      roles={MODIFIER_ROLES}
      title="Modifiers"
      heading="Only superadmins and recipe managers can manage modifiers"
      body="Ask a recipe manager if a modifier needs to be added or renamed."
      fallback={
        <TablePageSkeleton
          title="Modifiers"
          loadingLabel="Loading modifiers…"
          actionWidth="w-36"
          filterLayout="selects"
          selectCount={2}
          columnCount={COLUMN_COUNT}
          skeletonRow={(i) => <ModifierSkeletonRow index={i} />}
          head={
            <>
              <DataTableHead className={COL.modifier}>Modifier</DataTableHead>
              <DataTableHead className={`hidden md:table-cell ${COL.code}`}>Code</DataTableHead>
              <DataTableHead className={`hidden lg:table-cell ${COL.updated}`}>Updated</DataTableHead>
              <DataTableHead className={`hidden text-right sm:table-cell ${COL.usedOn}`}>Used on</DataTableHead>
              <DataTableHead className={`w-px ${COL.status}`}>Status</DataTableHead>
              <DataTableHead className={`w-px ${COL.view}`}>
                <span className="sr-only">Actions</span>
              </DataTableHead>
            </>
          }
        />
      }
    >
      <ModifiersPage />
    </RequireRole>
  );
}
