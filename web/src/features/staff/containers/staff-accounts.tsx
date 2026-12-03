"use client";

import dynamic from "next/dynamic";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { UserPlus } from "lucide-react";
import ActionNotice from "@/src/components/ui/molecules/action-notice";
import { Button } from "@/components/ui/button";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import { replaceSearchParams } from "@/src/lib/search-params";
import StaffFilterBar from "../components/organisms/staff-filter-bar";

const CreateStaffModal = dynamic(() => import("../components/organisms/create-staff-modal"), { ssr: false });
const EditStaffModal = dynamic(() => import("../components/organisms/edit-staff-modal"), { ssr: false });
const ResetPinModal = dynamic(() => import("../components/organisms/reset-pin-modal"), { ssr: false });
const StaffDetailModal = dynamic(() => import("../components/organisms/staff-detail-modal"), { ssr: false });
import Pagination from "@/src/components/ui/molecules/pagination";
import StaffTable from "../components/organisms/staff-table";
import { useDeactivateStaff } from "../hooks/useDeactivateStaff";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { USERS_PAGE_SIZE, useUser, useUsers } from "../hooks/useUsers";
import { userRoleSchema, type UserRole } from "../schemas/userSchema";
import {
  nextSort,
  toStaffMember,
  type StaffMember,
  type StaffSort,
  type StaffSortField,
  type StaffStatusFilter,
} from "../utils/staff";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

const VALID_ROLE = new Set<string>(userRoleSchema.options);
const VALID_SORT = new Set<string>(["name", "username", "role", "status"]);
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function parseSort(raw: string | null): StaffSort {
  const [by, order] = raw?.split(":") ?? [];
  if (!by || !VALID_SORT.has(by) || (order !== "asc" && order !== "desc")) return null;
  return { by: by as StaffSortField, order };
}

/** `currentUserId` hides Deactivate on your own row, so you can't lock yourself out by accident. */
export default function StaffAccounts({ currentUserId }: { currentUserId?: string }) {
  const searchParams = useSearchParams();
  const [query, setQuery] = useUrlSearch();
  const statusParam = searchParams.get("status")?.toLowerCase();
  const status: StaffStatusFilter =
    statusParam === "active" || statusParam === "inactive" ? statusParam : "all";
  const rawRole = searchParams.get("role")?.toUpperCase();
  const role: UserRole | undefined = rawRole && VALID_ROLE.has(rawRole) ? (rawRole as UserRole) : undefined;
  const sort = parseSort(searchParams.get("sort"));
  const staffParam = searchParams.get("staff");
  const validStaffParam = staffParam && UUID_RE.test(staffParam) ? staffParam : null;
  const search = useDebouncedValue(query.trim());
  const [creating, setCreating] = useState(false);
  const [createMounted, setCreateMounted] = useState(false);
  if (creating && !createMounted) setCreateMounted(true);

  const [viewing, setViewing] = useState<StaffMember | null>(null);
  const [manualOpen, setManualOpen] = useState(false);

  const [editOpen, setEditOpen] = useState(false);
  // Edit opened from a table row closes back to the table, not into the profile.
  const [editFromRow, setEditFromRow] = useState(false);
  // Outcome of a row action, shown above the table while no profile is open to show it.
  const [rowNotice, setRowNotice] = useState<string | null>(null);
  const [resetPinOpen, setResetPinOpen] = useState(false);
  // Confirms the last PIN reset on the profile it was made from.
  const [notice, setNotice] = useState<string | null>(null);

  function setStatus(next: StaffStatusFilter) {
    replaceSearchParams(searchParams, (params) => {
      if (next === "all") params.delete("status");
      else params.set("status", next);
    });
  }

  function setRole(next: UserRole | undefined) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("role", next);
      else params.delete("role");
    });
  }

  function setSort(next: StaffSort) {
    replaceSearchParams(searchParams, (params) => {
      if (next) params.set("sort", `${next.by}:${next.order}`);
      else params.delete("sort");
    });
  }

  const filterKey = `${status}|${role ?? ""}|${search}|${sort ? `${sort.by}:${sort.order}` : ""}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  const { data, error, isPending, isPlaceholderData, refetch, isRefetching } = useUsers({ status, search, role, sort, page });

  const staff = data?.data.map(toStaffMember) ?? [];
  const meta = data?.meta;
  const total = meta?.total ?? 0;

  const detailModalOpen = (Boolean(staffParam) && !editOpen && !resetPinOpen) || manualOpen;
  const linkedRow = staffParam ? (staff.find((member) => member.id === staffParam) ?? null) : null;
  const fallbackUserId = validStaffParam && !linkedRow && viewing?.id !== validStaffParam ? validStaffParam : null;
  const detail = useUser(fallbackUserId);
  const shown =
    viewing && (!validStaffParam || editOpen || resetPinOpen || viewing.id === validStaffParam)
      ? viewing
      : linkedRow ?? (detail.data && detail.data.user_id === validStaffParam ? toStaffMember(detail.data) : null);
  const detailLoading = Boolean(validStaffParam) && !shown && detail.isLoading;
  const detailError =
    staffParam && !shown && !detailLoading
      ? validStaffParam
        ? (detail.error?.message ?? "Staff account not found.")
        : "Staff account not found."
      : undefined;

  const { deactivate, error: deactivateError, resetError } = useDeactivateStaff((member) => {
    setViewing(member); // the modal now shows "Inactive" and hides the Deactivate button
    if (!detailModalOpen) setRowNotice(`${member.name} was deactivated and can no longer sign in.`);
  });

  function clearMessages() {
    resetError();
    setNotice(null);
    setRowNotice(null);
  }

  function view(member: StaffMember) {
    clearMessages();
    setViewing(member);
    setManualOpen(true);
    replaceSearchParams(searchParams, (params) => {
      params.set("staff", member.id);
    });
  }

  function handleDetailOpenChange(open: boolean) {
    if (!open && shown) setViewing(shown);
    setManualOpen(open);
    if (!open) {
      resetError();
      setNotice(null);
      const inUrl =
        Boolean(staffParam) ||
        (typeof window !== "undefined" && new URLSearchParams(window.location.search).has("staff"));
      if (inUrl) {
        replaceSearchParams(searchParams, (params) => {
          params.delete("staff");
        });
      }
    }
  }

  let emptyMessage: React.ReactNode = "No accounts match these filters.";
  if (error) emptyMessage = <LoadError message={error.message} onRetry={() => refetch()} retrying={isRefetching} />;
  else if (meta?.counts.all === 0 && !search && !role) emptyMessage = "No staff accounts yet.";

  return (
    <section className="motion-safe:animate-page-in">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <PageTitle>Staff accounts</PageTitle>
        <Button size="lg" className="h-10 px-4 font-semibold" onClick={() => setCreating(true)}>
          <UserPlus aria-hidden="true" />
          Add staff
        </Button>
      </div>

      <StaffFilterBar
        query={query}
        onQueryChange={setQuery}
        status={status}
        onStatusChange={setStatus}
        role={role}
        onRoleChange={setRole}
        counts={error ? undefined : meta?.counts}
        resultCount={error ? undefined : total}
      />

      {/* Row actions report here; the profile dialog reports its own. */}
      {detailModalOpen ? null : <ActionNotice error={deactivateError} message={rowNotice} onDismiss={clearMessages} />}

      <StaffTable
        staff={staff}
        currentUserId={currentUserId}
        sort={sort}
        onSort={(by) => setSort(nextSort(sort, by))}
        onView={view}
        onEdit={(member) => {
          clearMessages();
          setViewing(member);
          setEditFromRow(true);
          setEditOpen(true);
        }}
        onDeactivate={(member) => {
          clearMessages();
          setViewing(member);
          deactivate(member);
        }}
        loading={isPending}
        refreshing={isPlaceholderData}
        skeletonRows={staff.length || USERS_PAGE_SIZE}
        emptyMessage={emptyMessage}
        footer={
          total > 0 ? (
            <Pagination
              page={page}
              pageSize={USERS_PAGE_SIZE}
              total={total}
              totalPages={meta?.totalPages ?? 1}
              onPageChange={(next) => setPaging({ filterKey, page: next })}
            />
          ) : null
        }
      />

      {shown || detailModalOpen ? (
        <StaffDetailModal
          member={shown}
          open={detailModalOpen}
          onOpenChange={handleDetailOpenChange}
          onOpenChangeComplete={(open) => {
            if (!open && !editOpen && !resetPinOpen) setViewing(null);
          }}
          loading={detailLoading}
          loadError={detailError}
          onDeactivate={
            shown && shown.id === currentUserId
              ? undefined
              : (member) => {
                  setNotice(null);
                  deactivate(member);
                }
          }
          onEdit={(target) => {
            resetError();
            setNotice(null);
            setViewing(target);
            setManualOpen(false);
            setEditFromRow(false);
            setEditOpen(true);
          }}
          onResetPin={(target) => {
            resetError();
            setNotice(null);
            setViewing(target);
            setManualOpen(false);
            setResetPinOpen(true);
          }}
          error={deactivateError}
          notice={notice}
        />
      ) : null}

      {shown || resetPinOpen ? (
        <ResetPinModal
          member={shown}
          open={resetPinOpen}
          onOpenChange={(open) => {
            setResetPinOpen(open);
            if (!open) setManualOpen(true); // cancel goes back to the profile
          }}
          onReset={(member) => {
            setNotice(`${member.firstName}'s PIN has been reset. Share the new PIN with them in person.`);
            setResetPinOpen(false);
            setManualOpen(true);
          }}
        />
      ) : null}

      {shown || editOpen ? (
        <EditStaffModal
          member={shown}
          open={editOpen}
          onOpenChange={(open) => {
            setEditOpen(open);
            if (!open && !editFromRow) setManualOpen(true); // cancel goes back to the profile it came from
          }}
          onSaved={(user) => {
            const saved = toStaffMember(user);
            setViewing(saved);
            setEditOpen(false);
            if (editFromRow) setRowNotice(`${saved.name}'s account was updated.`);
            else setManualOpen(true);
          }}
        />
      ) : null}

      {createMounted ? (
        <CreateStaffModal
          open={creating}
          onOpenChange={setCreating}
          onCreated={(user) => {
            // Confirm by opening the new account's profile.
            setCreating(false);
            view(toStaffMember(user));
          }}
        />
      ) : null}
    </section>
  );
}
