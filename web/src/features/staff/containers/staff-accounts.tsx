"use client";

import dynamic from "next/dynamic";
import { useState } from "react";
import { UserPlus } from "lucide-react";
import ActionNotice from "@/src/components/ui/molecules/action-notice";
import { Button } from "@/components/ui/button";
import PageTitle from "@/src/features/dashboard/components/atoms/page-title";
import StaffFilterBar from "../components/organisms/staff-filter-bar";

const CreateStaffModal = dynamic(() => import("../components/organisms/create-staff-modal"), { ssr: false });
const EditStaffModal = dynamic(() => import("../components/organisms/edit-staff-modal"), { ssr: false });
const ResetPinModal = dynamic(() => import("../components/organisms/reset-pin-modal"), { ssr: false });
const StaffDetailModal = dynamic(() => import("../components/organisms/staff-detail-modal"), { ssr: false });
import Pagination from "@/src/components/ui/molecules/pagination";
import StaffTable from "../components/organisms/staff-table";
import { useDeactivateStaff } from "../hooks/useDeactivateStaff";
import { useDebouncedValue } from "@/src/hooks/useDebouncedValue";
import { USERS_PAGE_SIZE, useUsers } from "../hooks/useUsers";
import type { UserRole } from "../schemas/userSchema";
import { nextSort, toStaffMember, type StaffMember, type StaffSort, type StaffStatusFilter } from "../utils/staff";
import LoadError from "@/src/components/ui/molecules/load-error";
import { useUrlSearch } from "@/src/hooks/useUrlSearch";

/** `currentUserId` hides Deactivate on your own row, so you can't lock yourself out by accident. */
export default function StaffAccounts({ currentUserId }: { currentUserId?: string }) {
  const [query, setQuery] = useUrlSearch();
  const [status, setStatus] = useState<StaffStatusFilter>("all");
  const [role, setRole] = useState<UserRole | undefined>();
  const [sort, setSort] = useState<StaffSort>(null);
  const search = useDebouncedValue(query.trim());
  const [creating, setCreating] = useState(false);
  const [createMounted, setCreateMounted] = useState(false);
  if (creating && !createMounted) setCreateMounted(true);

  const [viewing, setViewing] = useState<StaffMember | null>(null);
  const [modalOpen, setModalOpen] = useState(false);

  const [editOpen, setEditOpen] = useState(false);
  // Edit opened from a table row closes back to the table, not into the profile.
  const [editFromRow, setEditFromRow] = useState(false);
  // Outcome of a row action, shown above the table while no profile is open to show it.
  const [rowNotice, setRowNotice] = useState<string | null>(null);
  const [resetPinOpen, setResetPinOpen] = useState(false);
  // Confirms the last PIN reset on the profile it was made from.
  const [notice, setNotice] = useState<string | null>(null);

  const { deactivate, error: deactivateError, resetError } = useDeactivateStaff((member) => {
    setViewing(member); // the modal now shows "Inactive" and hides the Deactivate button
    if (!modalOpen) setRowNotice(`${member.name} was deactivated and can no longer sign in.`);
  });

  function clearMessages() {
    resetError();
    setNotice(null);
    setRowNotice(null);
  }

  const filterKey = `${status}|${role ?? ""}|${search}|${sort ? `${sort.by}:${sort.order}` : ""}`;
  const [paging, setPaging] = useState({ filterKey, page: 1 });
  if (paging.filterKey !== filterKey) setPaging({ filterKey, page: 1 });
  const page = paging.filterKey === filterKey ? paging.page : 1;

  const { data, error, isPending, isPlaceholderData, refetch, isRefetching } = useUsers({ status, search, role, sort, page });

  const staff = data?.data.map(toStaffMember) ?? [];
  const meta = data?.meta;
  const total = meta?.total ?? 0;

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
      {modalOpen ? null : <ActionNotice error={deactivateError} message={rowNotice} onDismiss={clearMessages} />}

      <StaffTable
        staff={staff}
        currentUserId={currentUserId}
        sort={sort}
        onSort={(by) => setSort((current) => nextSort(current, by))}
        onView={(member) => {
          clearMessages();
          setViewing(member);
          setModalOpen(true);
        }}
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

      {viewing || modalOpen ? (
        <StaffDetailModal
          member={viewing}
          open={modalOpen}
          onOpenChange={(open) => {
            setModalOpen(open);
            if (!open) {
              resetError();
              setNotice(null);
            }
          }}
          onDeactivate={
            viewing && viewing.id === currentUserId
              ? undefined
              : (member) => {
                  setNotice(null);
                  deactivate(member);
                }
          }
          onEdit={() => {
            resetError();
            setNotice(null);
            setModalOpen(false);
            setEditFromRow(false);
            setEditOpen(true);
          }}
          onResetPin={() => {
            resetError();
            setNotice(null);
            setModalOpen(false);
            setResetPinOpen(true);
          }}
          error={deactivateError}
          notice={notice}
        />
      ) : null}

      {viewing || resetPinOpen ? (
        <ResetPinModal
          member={viewing}
          open={resetPinOpen}
          onOpenChange={(open) => {
            setResetPinOpen(open);
            if (!open) setModalOpen(true); // cancel goes back to the profile
          }}
          onReset={(member) => {
            setNotice(`${member.firstName}'s PIN has been reset. Share the new PIN with them in person.`);
            setResetPinOpen(false);
            setModalOpen(true);
          }}
        />
      ) : null}

      {viewing || editOpen ? (
        <EditStaffModal
          member={viewing}
          open={editOpen}
          onOpenChange={(open) => {
            setEditOpen(open);
            if (!open && !editFromRow) setModalOpen(true); // cancel goes back to the profile it came from
          }}
          onSaved={(user) => {
            const saved = toStaffMember(user);
            setViewing(saved);
            setEditOpen(false);
            if (editFromRow) setRowNotice(`${saved.name}'s account was updated.`);
            else setModalOpen(true);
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
            setViewing(toStaffMember(user));
            setModalOpen(true);
          }}
        />
      ) : null}
    </section>
  );
}
