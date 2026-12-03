import TablePageSkeleton, { DataTableHead } from "@/src/components/ui/organisms/table-page-skeleton";
import RequireRole from "@/src/features/auth/components/require-role";
import { BRAND_ROLES } from "@/src/features/auth/utils/webRoles";
import BrandSkeletonRow from "@/src/features/brands/components/molecules/brand-skeleton-row";
import BrandsPage from "@/src/features/brands/containers/brands";
import { COL, COLUMN_COUNT } from "@/src/features/brands/utils/table-columns";

// Reads ?q, ?status, ?brand from the URL.
export default function Brands() {
  return (
    <RequireRole
      roles={BRAND_ROLES}
      title="Brands"
      heading="Only superadmins can manage brands"
      body="Ask a superadmin if a brand needs to be added or changed."
      fallback={
        <TablePageSkeleton
          title="Brands"
          loadingLabel="Loading brands…"
          actionWidth="w-32"
          filterLayout="search-chips"
          selectCount={0}
          columnCount={COLUMN_COUNT}
          skeletonRow={(i) => <BrandSkeletonRow index={i} />}
          head={
            <>
              <DataTableHead className={`w-px ${COL.code}`}>Code</DataTableHead>
              <DataTableHead className={COL.name}>Name</DataTableHead>
              <DataTableHead className={`w-px ${COL.status}`}>Status</DataTableHead>
              <DataTableHead className={`w-px ${COL.view}`}>
                <span className="sr-only">Actions</span>
              </DataTableHead>
            </>
          }
        />
      }
    >
      <BrandsPage />
    </RequireRole>
  );
}
