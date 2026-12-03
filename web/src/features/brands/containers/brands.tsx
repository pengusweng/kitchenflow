"use client";

import dynamic from "next/dynamic";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { replaceSearchParams } from "@/src/lib/search-params";
import BrandsFilterBar from "../components/organisms/brands-filter-bar";
import BrandsTable from "../components/organisms/brands-table";

const BrandDetailModal = dynamic(() => import("../components/organisms/brand-detail-modal"), { ssr: false });
const CreateBrandModal = dynamic(() => import("../components/organisms/create-brand-modal"), { ssr: false });
const EditBrandModal = dynamic(() => import("../components/organisms/edit-brand-modal"), { ssr: false });
import { BRANDS_PAGE_SIZE, useBrand, useBrands } from "../hooks/useBrands";
import { useDeactivateBrand } from "../hooks/useDeactivateBrand";
import { toBrand, type Brand, type BrandStatusFilter } from "../utils/brands";
import ActionNotice from "@/src/components/ui/molecules/action-notice";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export default function BrandsPage() {
  const searchParams = useSearchParams();
  const [query, setQuery] = useUrlSearch();
  const statusParam = searchParams.get("status")?.toLowerCase();
  const status: BrandStatusFilter =
    statusParam === "active" || statusParam === "inactive" ? statusParam : "all";
  const brandParam = searchParams.get("brand");
  const validBrandParam = brandParam && UUID_RE.test(brandParam) ? brandParam : null;
  const search = useDebouncedValue(query.trim());
  const [creating, setCreating] = useState(false);
  const [createMounted, setCreateMounted] = useState(false);
  if (creating && !createMounted) setCreateMounted(true);

  const [viewing, setViewing] = useState<Brand | null>(null);
  const [manualOpen, setManualOpen] = useState(false);
  const [editOpen, setEditOpen] = useState(false);
  // Edit opened from a table row closes back to the table, not into the brand details.
  const [editFromRow, setEditFromRow] = useState(false);
  // Outcome of a row action, shown above the table while no dialog is open to show it.
  const [rowNotice, setRowNotice] = useState<string | null>(null);

  function setStatus(next: BrandStatusFilter) {
    replaceSearchParams(searchParams, (params) => {
      if (next === "all") params.delete("status");
      else params.set("status", next);
    });
  }

  // A new search or status starts back on page 1.
  const filterKey = `${status}|${search}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  const { data, error, isPending, isPlaceholderData, refetch, isRefetching } = useBrands({ status, search, page });

  const brands = data?.data.map(toBrand) ?? [];
  const meta = data?.meta;
  const total = meta?.total ?? 0;

  const detailModalOpen = (Boolean(brandParam) && !editOpen) || manualOpen;
  const linkedRow = brandParam ? (brands.find((b) => b.id === brandParam) ?? null) : null;
  const fallbackBrandId = validBrandParam && !linkedRow && viewing?.id !== validBrandParam ? validBrandParam : null;
  const detail = useBrand(fallbackBrandId);
  const shown =
    viewing && (!validBrandParam || editOpen || viewing.id === validBrandParam)
      ? viewing
      : linkedRow ?? (detail.data && detail.data.brand_id === validBrandParam ? toBrand(detail.data) : null);
  const detailLoading = Boolean(validBrandParam) && !shown && detail.isLoading;
  const detailError =
    brandParam && !shown && !detailLoading
      ? validBrandParam
        ? (detail.error?.message ?? "Brand not found.")
        : "Brand not found."
      : undefined;

  const { deactivate, error: deactivateError, resetError } = useDeactivateBrand((brand) => {
    setViewing(brand); // the modal now shows "Inactive" and hides its actions
    if (!detailModalOpen) setRowNotice(`${brand.name} was deactivated and has stopped selling.`);
  });

  function clearMessages() {
    resetError();
    setRowNotice(null);
  }

  function view(brand: Brand) {
    clearMessages();
    setViewing(brand);
    setManualOpen(true);
    replaceSearchParams(searchParams, (params) => {
      params.set("brand", brand.id);
    });
  }

  function handleDetailOpenChange(open: boolean) {
    if (!open && shown) setViewing(shown);
    setManualOpen(open);
    if (!open) {
      resetError();
      const inUrl =
        Boolean(brandParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("brand"));
      if (inUrl) {
        replaceSearchParams(searchParams, (params) => {
          params.delete("brand");
        });
      }
    }
  }

  let emptyMessage: React.ReactNode = "No brands match these filters.";
  if (error) emptyMessage = <LoadError message={error.message} onRetry={() => refetch()} retrying={isRefetching} />;
  else if (meta?.counts.all === 0 && !search) emptyMessage = "No brands yet.";

  return (
    <section className="motion-safe:animate-page-in">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <PageTitle>Brands</PageTitle>
        <Button size="lg" className="h-10 px-4 font-semibold" onClick={() => setCreating(true)}>
          <Plus aria-hidden="true" />
          Add brand
        </Button>
      </div>

      <BrandsFilterBar
        query={query}
        onQueryChange={setQuery}
        status={status}
        onStatusChange={setStatus}
        counts={error ? undefined : meta?.counts}
        resultCount={error ? undefined : total}
      />

      {detailModalOpen ? null : <ActionNotice error={deactivateError} message={rowNotice} onDismiss={clearMessages} />}

      <BrandsTable
        brands={brands}
        onView={view}
        onEdit={(brand) => {
          clearMessages();
          setViewing(brand);
          setEditFromRow(true);
          setEditOpen(true);
        }}
        onDeactivate={(brand) => {
          clearMessages();
          setViewing(brand);
          deactivate(brand);
        }}
        loading={isPending}
        refreshing={isPlaceholderData}
        skeletonRows={brands.length || BRANDS_PAGE_SIZE}
        emptyMessage={emptyMessage}
        footer={
          total > 0 ? (
            <Pagination
              page={page}
              pageSize={BRANDS_PAGE_SIZE}
              total={total}
              totalPages={meta?.totalPages ?? 1}
              onPageChange={(next) => setPaging({ filterKey, page: next })}
            />
          ) : null
        }
      />

      {shown || detailModalOpen ? (
        <BrandDetailModal
          brand={shown}
          open={detailModalOpen}
          onOpenChange={handleDetailOpenChange}
          onOpenChangeComplete={(open) => {
            if (!open && !editOpen) setViewing(null);
          }}
          loading={detailLoading}
          loadError={detailError}
          onDeactivate={(brand) => deactivate(brand)}
          onEdit={(target) => {
            resetError();
            setViewing(target);
            setManualOpen(false);
            setEditFromRow(false);
            setEditOpen(true);
          }}
          error={deactivateError}
        />
      ) : null}

      {shown || editOpen ? (
        <EditBrandModal
          brand={shown}
          open={editOpen}
          onOpenChange={(open) => {
            setEditOpen(open);
            if (!open && !editFromRow) setManualOpen(true); // cancel goes back to the brand details it came from
          }}
          onSaved={(brand) => {
            const saved = toBrand(brand);
            setViewing(saved);
            setEditOpen(false);
            if (editFromRow) setRowNotice(`${saved.name} was updated.`);
            else setManualOpen(true);
          }}
        />
      ) : null}

      {createMounted ? (
        <CreateBrandModal
          open={creating}
          onOpenChange={setCreating}
          onCreated={(brand) => {
            // Confirm by opening the new brand's details.
            setCreating(false);
            view(toBrand(brand));
          }}
        />
      ) : null}
    </section>
  );
}
