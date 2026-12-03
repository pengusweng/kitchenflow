"use client";

import dynamic from "next/dynamic";
import ActionNotice from "@/src/components/ui/molecules/action-notice";
import { Plus, X } from "lucide-react";
import { useState } from "react";
import { useSearchParams } from "next/navigation";
import { replaceSearchParams } from "@/src/lib/search-params";
import { Button } from "@/components/ui/button";
import Pagination from "@/src/components/ui/molecules/pagination";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { useRecipeBrands } from "@/src/features/recipes/hooks/useRecipeBrands";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import MenuFilterBar from "../components/organisms/menu-filter-bar";
import MenuTable from "../components/organisms/menu-table";

const DeactivateDialog = dynamic(() => import("@/src/components/ui/molecules/deactivate-dialog"), { ssr: false });
const CreateMenuItemModal = dynamic(() => import("../components/organisms/create-menu-item-modal"), { ssr: false });
const EditMenuItemModal = dynamic(() => import("../components/organisms/edit-menu-item-modal"), { ssr: false });
const MenuItemDetailModal = dynamic(() => import("../components/organisms/menu-item-detail-modal"), { ssr: false });
import { useMenu, useMenuItemByCode } from "../hooks/useMenu";
import {
  useCreateMenuItem,
  useSetMenuItemActive,
  useSetMenuItemAvailability,
  useUpdateMenuItem,
} from "../hooks/useMenuMutations";
import type { MenuPage as MenuPageData } from "../schemas/menuSchema";
import {
  MENU_PAGE_SIZE,
  NO_COUNTS,
  toMenuItem,
  type ActiveFilter,
  type AvailabilityFilter,
  type MenuBrand,
  type MenuCounts,
  type MenuItem,
} from "../utils/menu";
import { menuActionError } from "../utils/menu-errors";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

/** The API counts brands by id; the brand chips go by code. */
function toCounts(meta: MenuPageData["meta"] | undefined, brands: MenuBrand[]): MenuCounts {
  if (!meta) return NO_COUNTS;
  const none = { total: 0, unavailable: 0 };
  const byCode: MenuCounts["brands"] = { all: meta.counts.brands.all ?? none };
  for (const brand of brands) byCode[brand.code] = meta.counts.brands[brand.id] ?? none;
  return { brands: byCode, availability: meta.counts.availability };
}

type MenuPageProps = {
  /** Superadmins add, edit, deactivate and reactivate items; every role here can switch availability. */
  canManage: boolean;
};

// Every brand by default: in a shared kitchen one shortage takes items off
// several menus at once, and this is where staff look for what's off. Picking
// a brand narrows the same table, and the URL keeps it (?brand=GC) so someone
// who runs one brand can bookmark their view.
export default function MenuPage({ canManage }: MenuPageProps) {
  const { brands: allBrands, activeBrands, brandFor, isPending: brandsPending } = useRecipeBrands();

  const searchParams = useSearchParams();
  const brandParam = searchParams.get("brand")?.toUpperCase();
  const brandRecord = brandParam ? allBrands.find((b) => b.code === brandParam) : undefined;
  const brand = brandRecord?.code;

  const availabilityParam = searchParams.get("availability");
  const availability: AvailabilityFilter =
    availabilityParam === "available" || availabilityParam === "unavailable" ? availabilityParam : "all";

  const [query, setQuery] = useUrlSearch();
  const statusParam = searchParams.get("status")?.toLowerCase();
  const active: ActiveFilter | undefined =
    statusParam === "all" ? undefined : statusParam === "inactive" ? "inactive" : "active";
  const search = useDebouncedValue(query.trim());

  // Any filter change returns to page 1.
  const filterKey = `${brand ?? ""}|${availability}|${active ?? ""}|${search}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  // A ?brand= link waits for the brands, so the table shows skeletons instead of flashing every brand first.
  const waitingForBrand = Boolean(brandParam) && brandsPending;
  const menu = useMenu(
    {
      page,
      limit: MENU_PAGE_SIZE,
      status: active,
      availability,
      brandId: brandRecord?.id,
      search: search || undefined,
    },
    !waitingForBrand,
  );
  const rows = (menu.data?.data ?? []).map((record) => toMenuItem(record, brandFor));
  const counts = toCounts(menu.data?.meta, allBrands);
  const total = menu.data?.meta.total ?? 0;
  const totalPages = Math.max(1, menu.data?.meta.totalPages ?? 1);
  // A retired brand gets a chip only while it still has items to show.
  const chipBrands = allBrands.filter(
    (b) => activeBrands.some((a) => a.id === b.id) || (counts.brands[b.code]?.total ?? 0) > 0,
  );

  // The open item, kept apart from the table so it stays put while the page
  // reloads or after it drops out of the current filter.
  const [viewing, setViewing] = useState<MenuItem | null>(null);
  const [modalOpen, setModalOpen] = useState(false);
  const [editOpen, setEditOpen] = useState(false);
  const [editFromRow, setEditFromRow] = useState(false);
  const [deactivating, setDeactivating] = useState<MenuItem | null>(null);
  const [rowNotice, setRowNotice] = useState<string | null>(null);
  const [creating, setCreating] = useState(false);

  // A link can open one item's modal (?item=CODE), e.g. from a recipe's "Used by" list.
  // It opens once per code, whatever page or filter the table is on.
  const itemParam = searchParams.get("item");
  const linkedItem = useMenuItemByCode(itemParam);
  const [openedLink, setOpenedLink] = useState<string | null>(null);
  const linkedItemLoading = Boolean(itemParam) && openedLink !== itemParam && (brandsPending || linkedItem.isPending);
  if (itemParam && openedLink !== itemParam && !brandsPending && linkedItem.isFetched) {
    setOpenedLink(itemParam);
    if (linkedItem.data) {
      setViewing(toMenuItem(linkedItem.data, brandFor));
      setModalOpen(true);
    } else {
      setRowNotice(linkedItem.error ? linkedItem.error.message : `No menu item has the code ${itemParam}.`);
    }
  }
  const detailModalOpen = modalOpen || linkedItemLoading;
  const setDetailOpen = (open: boolean) => {
    setModalOpen(open);
    if (!open) {
      setOpenedLink(null);
      const inUrl =
        Boolean(itemParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("item"));
      if (inUrl) replaceSearchParams(searchParams, (params) => params.delete("item"));
    }
  };

  const createItem = useCreateMenuItem();
  const updateItem = useUpdateMenuItem();
  const setItemActive = useSetMenuItemActive();
  const setAvailabilityOf = useSetMenuItemAvailability();
  const [availabilityError, setAvailabilityError] = useState<string | null>(null);

  function setActive(next: ActiveFilter | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next === undefined) params.set("status", "all");
      else if (next === "inactive") params.set("status", "inactive");
      else params.delete("status");
    });
  }

  function setBrand(code: string | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (code) params.set("brand", code);
      else params.delete("brand");
    });
  }

  function setAvailability(next: AvailabilityFilter) {
    replaceSearchParams(searchParams, (params) => {
      if (next === "all") params.delete("availability");
      else params.set("availability", next);
    });
  }

  function view(item: MenuItem) {
    setRowNotice(null);
    setItemActive.reset();
    setAvailabilityError(null);
    setOpenedLink(item.code);
    setViewing(item);
    setModalOpen(true);
    replaceSearchParams(searchParams, (params) => {
      params.set("item", item.code);
    });
  }

  function setItemAvailability(target: MenuItem, available: boolean) {
    setAvailabilityError(null);
    const patchViewing = (value: boolean) =>
      setViewing((current) => (current?.id === target.id ? { ...current, available: value } : current));
    patchViewing(available);
    setAvailabilityOf.mutate(
      { id: target.id, available },
      {
        onError: (error) => {
          patchViewing(!available);
          setAvailabilityError(`${target.name}: ${menuActionError(error, "availability")}`);
        },
      },
    );
  }

  function changeStatus(target: MenuItem, nextActive: boolean) {
    // The modal stays open and now reads "Inactive", with Reactivate in place of Edit.
    setItemActive.mutate(
      { id: target.id, active: nextActive },
      {
        onSuccess: (record) =>
          setViewing((current) =>
            current?.id === target.id
              ? {
                  ...current,
                  active: record.is_active,
                  available: record.is_available,
                }
              : current,
          ),
      },
    );
  }

  const filtered = Boolean(query.trim() || brand || availability !== "all" || active !== "active");
  let emptyMessage: React.ReactNode = filtered ? "No menu items match these filters." : "No menu items yet.";
  if (menu.error)
    emptyMessage = <LoadError message={menu.error.message} onRetry={() => menu.refetch()} retrying={menu.isRefetching} />;

  let detailError: string | null = availabilityError;
  if (setItemActive.error)
    detailError = menuActionError(setItemActive.error, setItemActive.variables?.active ? "reactivate" : "deactivate");

  return (
    <section className="motion-safe:animate-page-in">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <PageTitle>Menu & availability</PageTitle>
        {canManage ? (
          <Button size="lg" className="h-10 px-4 font-semibold" onClick={() => setCreating(true)}>
            <Plus aria-hidden="true" />
            Add menu item
          </Button>
        ) : null}
      </div>

      <MenuFilterBar
        query={query}
        onQueryChange={setQuery}
        active={active}
        onActiveChange={setActive}
        brands={chipBrands}
        brandsLoading={brandsPending}
        brand={brand}
        onBrandChange={setBrand}
        availability={availability}
        onAvailabilityChange={setAvailability}
        counts={menu.error || !menu.data ? undefined : counts}
        resultCount={menu.error ? undefined : total}
        onClear={
          filtered
            ? () => {
                setQuery("");
                replaceSearchParams(searchParams, (params) => {
                  for (const key of ["q", "brand", "availability", "status"]) params.delete(key);
                });
              }
            : undefined
        }
      />

      {availabilityError && !modalOpen ? (
        <div
          role="alert"
          className="mt-4 flex items-start justify-between gap-3 rounded-lg bg-destructive/8 py-2 pr-2 pl-3 text-sm leading-5 text-danger-ink"
        >
          <p className="py-1">{availabilityError}</p>
          <Button
            variant="ghost"
            size="icon"
            className="size-8 shrink-0 text-danger-ink"
            onClick={() => setAvailabilityError(null)}
          >
            <X aria-hidden="true" className="size-4" />
            <span className="sr-only">Dismiss</span>
          </Button>
        </div>
      ) : null}

      <ActionNotice message={rowNotice} onDismiss={() => setRowNotice(null)} />

      <MenuTable
        items={rows}
        showBrand={!brand}
        onAvailabilityChange={setItemAvailability}
        onView={view}
        onEdit={canManage ? (item) => {
          setItemActive.reset();
          setRowNotice(null);
          setViewing(item);
          setEditFromRow(true);
          setEditOpen(true);
        } : undefined}
        onDeactivate={canManage ? (item) => {
          setItemActive.reset();
          setRowNotice(null);
          setDeactivating(item);
        } : undefined}
        loading={menu.isPending || brandsPending}
        refreshing={menu.isPlaceholderData}
        emptyMessage={emptyMessage}
        footer={
          total > 0 ? (
            <Pagination
              page={Math.min(page, totalPages)}
              pageSize={MENU_PAGE_SIZE}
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
          description="It will stop selling and become unavailable. You can reactivate it later."
          open={deactivating !== null}
          onOpenChange={(open) => { if (!open) setDeactivating(null); }}
          pending={setItemActive.isPending}
          error={setItemActive.error ? menuActionError(setItemActive.error, "deactivate") : null}
          onConfirm={() => {
            if (!deactivating) return;
            setItemActive.mutate({ id: deactivating.id, active: false }, {
              onSuccess: () => {
                setRowNotice(`${deactivating.name} was deactivated.`);
                setDeactivating(null);
              },
            });
          }}
        />
      ) : null}

      {viewing || detailModalOpen ? (
        <MenuItemDetailModal
          item={viewing}
          open={detailModalOpen}
          onOpenChange={setDetailOpen}
          onOpenChangeComplete={(open) => {
            if (!open && !editOpen) setViewing(null);
          }}
          loading={linkedItemLoading && !viewing}
          onAvailabilityChange={setItemAvailability}
          canManage={canManage}
          busy={setItemActive.isPending}
          error={detailError}
          onEdit={() => {
            setModalOpen(false);
            setEditFromRow(false);
            setEditOpen(true);
          }}
          onDeactivate={(target) => changeStatus(target, false)}
          onReactivate={(target) => changeStatus(target, true)}
        />
      ) : null}

      {canManage ? (
        <>
          {viewing || editOpen ? (
            <EditMenuItemModal
              item={viewing}
              open={editOpen}
              onOpenChange={(open) => {
                setEditOpen(open);
                if (!open && !editFromRow) setModalOpen(true); // cancel goes back to the item's details
              }}
              onSubmit={async (values, photo) => {
                if (!viewing) return;
                const saved = await updateItem.mutateAsync({
                  item: viewing,
                  values,
                  photo,
                });
                setViewing(toMenuItem(saved, brandFor));
                setEditOpen(false);
                if (editFromRow) setRowNotice(`${viewing.name} was updated.`);
                else setModalOpen(true); // the details show what was saved
              }}
            />
          ) : null}

          {creating ? (
            <CreateMenuItemModal
              open={creating}
              onOpenChange={setCreating}
              brands={activeBrands}
              defaultBrand={brand}
              onSubmit={async (input) => {
                const created = await createItem.mutateAsync(input);
                // Confirm by opening the new item's details.
                setCreating(false);
                view(toMenuItem(created, brandFor));
              }}
            />
          ) : null}
        </>
      ) : null}
    </section>
  );
}
