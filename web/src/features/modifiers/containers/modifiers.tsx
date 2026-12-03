"use client";

import dynamic from "next/dynamic";
import { useSearchParams } from "next/navigation";
import ActionNotice from "@/src/components/ui/molecules/action-notice";
import { Plus } from "lucide-react";
import { useState } from "react";
import { Button } from "@/components/ui/button";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useRecipeBrands } from "@/src/features/recipes/hooks/useRecipeBrands";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { replaceSearchParams } from "@/src/lib/search-params";
import ModifiersFilterBar from "../components/organisms/modifiers-filter-bar";
import ModifiersTable from "../components/organisms/modifiers-table";

const DeactivateDialog = dynamic(() => import("@/src/components/ui/molecules/deactivate-dialog"), { ssr: false });
const CreateModifierModal = dynamic(() => import("../components/organisms/create-modifier-modal"), { ssr: false });
const EditModifierModal = dynamic(() => import("../components/organisms/edit-modifier-modal"), { ssr: false });
const ModifierDetailModal = dynamic(() => import("../components/organisms/modifier-detail-modal"), { ssr: false });
import { useCreateModifier, useSetModifierActive, useUpdateModifier } from "../hooks/useModifierMutations";
import { useModifier, useModifiers } from "../hooks/useModifiers";
import { modifierStatusError } from "../utils/modifier-errors";
import { MODIFIER_PAGE_SIZE, toModifier, toModifierUses, type Modifier, type StatusFilter } from "../utils/modifiers";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// The shared catalog of add-ons ("Extra rice", "Oat milk"). Each menu item
// picks which ones it offers and at what price; this page owns what they're
// called and whether they're still in use. Search, filters, and the open
// modifier live in the URL (?q, ?brand, ?status, ?modifier); paging and
// filtering happen on the API (GET /modifiers), in name order.
export default function ModifiersPage() {
  const searchParams = useSearchParams();
  const brands = useRecipeBrands();

  const [query, setQuery] = useUrlSearch();
  const brandParam = searchParams.get("brand")?.toUpperCase();
  const brandRecord = brandParam ? brands.brands.find((b) => b.code === brandParam) : undefined;
  const brand = brandRecord?.code;

  const statusParam = searchParams.get("status")?.toLowerCase();
  const status: StatusFilter | undefined =
    statusParam === "all" ? undefined : statusParam === "inactive" ? "inactive" : "active";

  const modifierParam = searchParams.get("modifier");
  const validModifierParam = modifierParam && UUID_RE.test(modifierParam) ? modifierParam : null;

  const search = useDebouncedValue(query.trim());

  function setBrand(code: string | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (code) params.set("brand", code);
      else params.delete("brand");
    });
  }

  function setStatus(next: StatusFilter | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next === undefined) params.set("status", "all");
      else if (next === "inactive") params.set("status", "inactive");
      else params.delete("status");
    });
  }

  // Any filter change returns to page 1.
  const filterKey = `${brand ?? ""}|${status ?? ""}|${search}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  // A ?brand= link waits for the brands, so the table doesn't flash every brand first.
  const waitingForBrand = Boolean(brandParam) && brands.isPending;
  const modifiers = useModifiers(
    {
      page,
      limit: MODIFIER_PAGE_SIZE,
      status: status ?? "all",
      search: search || undefined,
      brandId: brandRecord?.id,
      sortBy: "name",
      sortOrder: "asc",
    },
    !waitingForBrand,
  );
  const rows = (modifiers.data?.data ?? []).map((record) => toModifier(record));
  const total = modifiers.data?.meta.total ?? 0;
  const totalPages = Math.max(1, modifiers.data?.meta.totalPages ?? 1);

  // The row that was opened, kept so the modals stay put if it leaves the page
  // or while the detail dialog animates shut; its own request brings the menu
  // items and anything changed since, and also loads a deep-linked ?modifier=.
  const [viewing, setViewing] = useState<Modifier | null>(null);
  const [manualOpen, setManualOpen] = useState(false);
  const [editOpen, setEditOpen] = useState(false);
  const [editFromRow, setEditFromRow] = useState(false);
  const [deactivating, setDeactivating] = useState<Modifier | null>(null);
  const [rowNotice, setRowNotice] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);

  const detailModalOpen = (Boolean(modifierParam) && !editOpen) || manualOpen;
  const targetModifierId = editOpen && viewing ? viewing.id : (validModifierParam ?? viewing?.id ?? null);
  const detail = useModifier(targetModifierId);
  const linkedRow = modifierParam ? (rows.find((row) => row.id === modifierParam) ?? null) : null;
  const shown =
    detail.data && detail.data.modifier_id === targetModifierId
      ? toModifier(detail.data, detail.data.menu_item_modifiers_modifier.length)
      : viewing && viewing.id === targetModifierId
        ? viewing
        : linkedRow;
  const uses =
    detail.data && detail.data.modifier_id === targetModifierId
      ? toModifierUses(detail.data, brands.brandFor)
      : undefined;
  const detailLoading = Boolean(validModifierParam) && !shown && detail.isLoading;
  const detailError =
    modifierParam && !shown && !detailLoading
      ? validModifierParam
        ? (detail.error?.message ?? "Modifier not found.")
        : "Modifier not found."
      : undefined;

  const createModifier = useCreateModifier();
  const updateModifier = useUpdateModifier();
  const setActive = useSetModifierActive();

  function view(modifier: Modifier) {
    setRowNotice(null);
    setActive.reset();
    setViewing(modifier);
    setManualOpen(true);
    replaceSearchParams(searchParams, (params) => {
      params.set("modifier", modifier.id);
    });
  }

  function handleDetailOpenChange(open: boolean) {
    if (!open && shown) setViewing(shown);
    setManualOpen(open);
    if (!open) {
      const inUrl =
        Boolean(modifierParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("modifier"));
      if (inUrl) {
        replaceSearchParams(searchParams, (params) => {
          params.delete("modifier");
        });
      }
    }
  }

  function changeStatus(target: Modifier, active: boolean) {
    // The modal stays open and now reads "Inactive", with Reactivate in place of Edit.
    setActive.mutate(
      { id: target.id, active },
      {
        onSuccess: (record) => setViewing(toModifier(record, target.useCount)),
      },
    );
  }

  const filtered = Boolean(query.trim() || brand || status !== "active");
  let emptyMessage: React.ReactNode = filtered ? "No modifiers match these filters." : "No modifiers yet.";
  if (modifiers.error)
    emptyMessage = (
      <LoadError message={modifiers.error.message} onRetry={() => modifiers.refetch()} retrying={modifiers.isRefetching} />
    );

  return (
    <section className="motion-safe:animate-page-in">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <PageTitle>Modifiers</PageTitle>
        <Button size="lg" className="h-10 px-4 font-semibold" onClick={() => setCreating(true)}>
          <Plus aria-hidden="true" />
          Add modifier
        </Button>
      </div>

      <ModifiersFilterBar
        query={query}
        onQueryChange={setQuery}
        status={status}
        onStatusChange={setStatus}
        brands={brands.brands}
        brand={brand}
        onBrandChange={setBrand}
        resultCount={modifiers.error ? undefined : total}
        onClear={
          filtered
            ? () => {
                setQuery("");
                replaceSearchParams(searchParams, (params) => {
                  params.delete("q");
                  params.delete("brand");
                  params.delete("status");
                });
              }
            : undefined
        }
      />

      <ActionNotice message={rowNotice} onDismiss={() => setRowNotice(null)} />

      <ModifiersTable
        modifiers={rows}
        onView={view}
        onEdit={(modifier) => {
          setActive.reset();
          setRowNotice(null);
          setViewing(modifier);
          setEditFromRow(true);
          setEditOpen(true);
        }}
        onDeactivate={(modifier) => {
          setActive.reset();
          setRowNotice(null);
          setDeactivating(modifier);
        }}
        loading={modifiers.isPending}
        refreshing={modifiers.isPlaceholderData}
        emptyMessage={emptyMessage}
        footer={
          total > 0 ? (
            <Pagination
              page={Math.min(page, totalPages)}
              pageSize={MODIFIER_PAGE_SIZE}
              total={total}
              totalPages={totalPages}
              onPageChange={(next) => setPaging({ filterKey, page: next })}
            />
          ) : null
        }
      />

      {deactivating !== null ? (
        <DeactivateDialog
          name={deactivating?.name ?? ""}
          description="It will no longer be offered on menu items. You can reactivate it later."
          open={deactivating !== null}
          onOpenChange={(open) => { if (!open) setDeactivating(null); }}
          pending={setActive.isPending}
          error={setActive.error ? modifierStatusError(setActive.error, "deactivate") : null}
          onConfirm={() => {
            if (!deactivating) return;
            setActive.mutate({ id: deactivating.id, active: false }, {
              onSuccess: () => {
                setRowNotice(`${deactivating.name} was deactivated.`);
                setDeactivating(null);
              },
            });
          }}
        />
      ) : null}

      {shown || detailModalOpen ? (
        <ModifierDetailModal
          modifier={shown}
          uses={uses}
          usesError={detail.error?.message}
          open={detailModalOpen}
          onOpenChange={handleDetailOpenChange}
          onOpenChangeComplete={(open) => {
            if (!open && !editOpen) setViewing(null);
          }}
          loading={detailLoading}
          loadError={detailError}
          brands={brands.brands}
          onEdit={(target) => {
            setViewing(target);
            setManualOpen(false);
            setEditFromRow(false);
            setEditOpen(true);
          }}
          onDeactivate={(target) => changeStatus(target, false)}
          onReactivate={(target) => changeStatus(target, true)}
          pending={setActive.isPending}
          actionError={
            setActive.error
              ? modifierStatusError(setActive.error, setActive.variables?.active ? "reactivate" : "deactivate")
              : undefined
          }
        />
      ) : null}

      {shown || editOpen ? (
        <EditModifierModal
          modifier={shown}
          open={editOpen}
          onOpenChange={(open) => {
            setEditOpen(open);
            if (!open && !editFromRow) setManualOpen(true); // cancel goes back to the modifier's details
          }}
          onSubmit={async (payload) => {
            if (!shown) return;
            const saved = await updateModifier.mutateAsync({
              id: shown.id,
              payload,
            });
            setViewing(toModifier(saved, shown.useCount));
            setEditOpen(false);
            if (editFromRow) setRowNotice(`${shown.name} was updated.`);
            else setManualOpen(true); // the details show what was saved
          }}
        />
      ) : null}

      {creating ? (
        <CreateModifierModal
          open={creating}
          onOpenChange={setCreating}
          onSubmit={async (payload) => {
            const created = await createModifier.mutateAsync(payload);
            // Confirm by opening the new modifier's details.
            setCreating(false);
            view(toModifier(created));
          }}
        />
      ) : null}
    </section>
  );
}
