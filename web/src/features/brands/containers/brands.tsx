"use client";

import dynamic from "next/dynamic";
import { useState } from "react";
import { Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import BrandsFilterBar from "../components/organisms/brands-filter-bar";
import BrandsTable from "../components/organisms/brands-table";

const BrandDetailModal = dynamic(() => import("../components/organisms/brand-detail-modal"), { ssr: false });
const CreateBrandModal = dynamic(() => import("../components/organisms/create-brand-modal"), { ssr: false });
const EditBrandModal = dynamic(() => import("../components/organisms/edit-brand-modal"), { ssr: false });
import { BRANDS_PAGE_SIZE, useBrands } from "../hooks/useBrands";
import { useDeactivateBrand } from "../hooks/useDeactivateBrand";
import { toBrand, type Brand, type BrandStatusFilter } from "../utils/brands";
import ActionNotice from "@/src/components/ui/molecules/action-notice";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

export default function BrandsPage() {
  const [query, setQuery] = useUrlSearch();
  const [status, setStatus] = useState<BrandStatusFilter>("all");
  const search = useDebouncedValue(query.trim());
  const [creating, setCreating] = useState(false);
  const [createMounted, setCreateMounted] = useState(false);
  if (creating && !createMounted) setCreateMounted(true);

  const [viewing, setViewing] = useState<Brand | null>(null);
  const [modalOpen, setModalOpen] = useState(false);
  const [editOpen, setEditOpen] = useState(false);
  // Edit opened from a table row closes back to the table, not into the brand details.
  const [editFromRow, setEditFromRow] = useState(false);
  // Outcome of a row action, shown above the table while no dialog is open to show it.
  const [rowNotice, setRowNotice] = useState<string | null>(null);

  const { deactivate, error: deactivateError, resetError } = useDeactivateBrand((brand) => {
    setViewing(brand); // the modal now shows "Inactive" and hides its actions
    if (!modalOpen) setRowNotice(`${brand.name} was deactivated and has stopped selling.`);
  });

  function clearMessages() {
    resetError();
    setRowNotice(null);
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

      {modalOpen ? null : <ActionNotice error={deactivateError} message={rowNotice} onDismiss={clearMessages} />}

      <BrandsTable
        brands={brands}
        onView={(brand) => {
          clearMessages();
          setViewing(brand);
          setModalOpen(true);
        }}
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

      {viewing || modalOpen ? (
        <BrandDetailModal
          brand={viewing}
          open={modalOpen}
          onOpenChange={(open) => {
            setModalOpen(open);
            if (!open) resetError();
          }}
          onDeactivate={(brand) => deactivate(brand)}
          onEdit={() => {
            resetError();
            setModalOpen(false);
            setEditFromRow(false);
            setEditOpen(true);
          }}
          error={deactivateError}
        />
      ) : null}

      {viewing || editOpen ? (
        <EditBrandModal
          brand={viewing}
          open={editOpen}
          onOpenChange={(open) => {
            setEditOpen(open);
            if (!open && !editFromRow) setModalOpen(true); // cancel goes back to the brand details it came from
          }}
          onSaved={(brand) => {
            const saved = toBrand(brand);
            setViewing(saved);
            setEditOpen(false);
            if (editFromRow) setRowNotice(`${saved.name} was updated.`);
            else setModalOpen(true);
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
            setViewing(toBrand(brand));
            setModalOpen(true);
          }}
        />
      ) : null}
    </section>
  );
}
