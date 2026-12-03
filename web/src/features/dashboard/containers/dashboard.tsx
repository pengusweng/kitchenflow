"use client";

import {
  AlertTriangle,
  Archive,
  BookOpen,
  CircleCheck,
  CircleOff,
  Clock3,
  Flame,
  ReceiptText,
} from "lucide-react";
import { isWebRole, type WebRole } from "@/src/features/auth/utils/webRoles";
import AccountSecurityCard from "@/src/features/account-security/components/organisms/account-security-card";
import PageTitle from "../components/atoms/page-title";
import SummaryStrip, { type SummaryStripItem } from "../components/molecules/summary-strip";
import WorkspaceHeader from "../components/molecules/workspace-header";
import BrandOperationsSection from "../components/organisms/brand-operations-section";
import KitchenActivityPanel from "../components/organisms/kitchen-activity-panel";
import NeedsAttentionPanel from "../components/organisms/needs-attention-panel";
import RecentRecipesPanel from "../components/organisms/recent-recipes-panel";
import { useWorkspaceData, type WorkspaceData } from "../hooks/useWorkspaceData";
import { formatRole } from "../utils/formatRole";
import {
  formatBusinessDate,
  formatUpdatedTime,
  kitchenHref,
  menuHref,
  ordersHref,
  recipesHref,
  timeGreeting,
} from "../utils/workspace";

type WorkspacePageProps = {
  userId?: string;
  firstName: string;
  role: string;
};

function buildSummaryItems(role: WebRole, data: WorkspaceData): { label: string; items: SummaryStripItem[] } {
  if (role === "RECIPE_MANAGER") {
    return {
      label: "Recipe overview",
      items: [
        {
          id: "total-recipes",
          label: "Total recipes",
          icon: BookOpen,
          value: data.recipes.total.value,
          isLoading: data.recipes.total.isLoading,
          isError: data.recipes.total.isError,
          href: recipesHref({ status: "all" }),
        },
        {
          id: "active-recipes",
          label: "Active",
          icon: CircleCheck,
          value: data.recipes.active.value,
          isLoading: data.recipes.active.isLoading,
          isError: data.recipes.active.isError,
          href: recipesHref({ status: "active" }),
        },
        {
          id: "inactive-recipes",
          label: "Inactive",
          icon: Archive,
          value: data.recipes.inactive.value,
          isLoading: data.recipes.inactive.isLoading,
          isError: data.recipes.inactive.isError,
          href: recipesHref({ status: "inactive" }),
          tone: "muted",
        },
      ],
    };
  }

  if (role === "KITCHEN_HEAD") {
    const kitchenError = Boolean(data.kitchen.error) && !data.kitchen.summary;
    return {
      label: "Kitchen summary",
      items: [
        {
          id: "active-tickets",
          label: "Active tickets",
          icon: Flame,
          value: data.kitchen.summary ? data.kitchen.summary.totalOpen : null,
          isLoading: data.kitchen.isLoading,
          isError: kitchenError,
          href: kitchenHref({ day: data.today }),
        },
        {
          id: "needs-attention",
          label: "Needs attention",
          icon: AlertTriangle,
          value: data.kitchen.summary ? data.kitchen.summary.flaggedTickets.length : null,
          isLoading: data.kitchen.isLoading,
          isError: kitchenError,
          href: kitchenHref({ day: data.today }),
          tone: "attention",
        },
        {
          id: "unavailable-items",
          label: "Unavailable items",
          icon: CircleOff,
          value: data.unavailableItems.value,
          isLoading: data.unavailableItems.isLoading,
          isError: data.unavailableItems.isError,
          href: menuHref({ availability: "unavailable" }),
          tone: "attention",
        },
      ],
    };
  }

  const from = data.today;
  const to = data.today;
  return {
    label: "Today's orders",
    items: [
      {
        id: "orders-today",
        label: "Orders today",
        icon: ReceiptText,
        value: data.orders.total.value,
        isLoading: data.orders.total.isLoading,
        isError: data.orders.total.isError,
        href: ordersHref({ from, to }),
      },
      {
        id: "paid-orders",
        label: "Paid orders",
        icon: CircleCheck,
        value: data.orders.paid.value,
        isLoading: data.orders.paid.isLoading,
        isError: data.orders.paid.isError,
        href: ordersHref({ from, to, payment: "PAID" }),
      },
      {
        id: "unpaid-orders",
        label: "Unpaid orders",
        icon: Clock3,
        value: data.orders.unpaid.value,
        isLoading: data.orders.unpaid.isLoading,
        isError: data.orders.unpaid.isError,
        href: ordersHref({ from, to, payment: "UNPAID" }),
        tone: "attention",
      },
    ],
  };
}

function AuthorizedWorkspace({ userId, firstName, role }: { userId?: string; firstName: string; role: WebRole }) {
  const data = useWorkspaceData(role);
  const greeting = timeGreeting(firstName, data.now);
  const businessDate = formatBusinessDate(data.today, data.now);
  const updatedTime = formatUpdatedTime(data.lastUpdatedAt, data.today);
  const summary = buildSummaryItems(role, data);
  const roleLabel = formatRole(role);

  const brandsProps = {
    mode: "operations",
    rows: data.brandOperations,
    brandsLoading: data.brandsLoading,
    brandsError: data.brandsError,
    menuLoading: data.unavailableItems.isLoading,
    menuError: data.unavailableItems.isError,
    onRetry: data.refreshAll,
  } as const;

  // Nothing on the line: no queue to show, so no queue column. The numbers and
  // the kitchen's one-line status share a row, the brand cards sit under them,
  // and the page ends where the content does instead of framing empty space.
  const lineClear = data.kitchen.summary !== null && data.kitchen.summary.totalOpen === 0;
  const calmLayout = (
    <div className="space-y-4 xl:space-y-5">
      <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_minmax(20rem,24rem)] xl:gap-5">
        <SummaryStrip label={summary.label} items={summary.items} />
        <KitchenActivityPanel
          summary={data.kitchen.summary}
          day={data.today}
          streamStatus={data.kitchen.streamStatus}
          isLoading={data.kitchen.isLoading}
          error={data.kitchen.error}
          onRetry={data.refreshAll}
        />
      </div>
      {/* Room to spare, so the brands get their full logo cards. */}
      <BrandOperationsSection {...brandsProps} layout="cards" />
    </div>
  );

  // Tickets on the line: the queue takes the wide column; the numbers, the
  // stage breakdown and the brands stack in a narrow column beside it. Below
  // xl they fall into one column, numbers first.
  const kitchenLayout = (
    <div className="grid gap-4 xl:grid-cols-[minmax(0,1fr)_minmax(20rem,24rem)] xl:grid-rows-[auto_auto_1fr] xl:items-start xl:gap-5">
      <SummaryStrip label={summary.label} items={summary.items} dense className="xl:col-start-2" />
      <NeedsAttentionPanel
        flaggedTickets={data.kitchen.summary?.flaggedTickets ?? []}
        longestOpen={data.kitchen.summary?.longestOpen ?? []}
        day={data.today}
        streamStatus={data.kitchen.streamStatus}
        hasData={data.kitchen.summary !== null}
        isLoading={data.kitchen.isLoading}
        error={data.kitchen.error}
        onRetry={data.refreshAll}
        // Sized by its rows, not stretched to the side column: one ticket, one short card.
        className="xl:col-start-1 xl:row-span-3 xl:row-start-1"
      />
      <div className="xl:col-start-2">
        <KitchenActivityPanel
          summary={data.kitchen.summary}
          day={data.today}
          streamStatus={data.kitchen.streamStatus}
          isLoading={data.kitchen.isLoading}
          error={data.kitchen.error}
          onRetry={data.refreshAll}
        />
      </div>
      <div className="xl:col-start-2">
        <BrandOperationsSection {...brandsProps} layout="rows" />
      </div>
    </div>
  );

  return (
    <div className="w-full space-y-5 motion-safe:animate-page-in">
      <WorkspaceHeader
        greeting={greeting}
        roleLabel={roleLabel}
        businessDate={businessDate}
        day={data.today}
        updatedTime={updatedTime}
        lastUpdatedAt={data.lastUpdatedAt}
        isRefreshing={data.isRefreshing}
        onRefresh={data.refreshAll}
      />

      {role === "RECIPE_MANAGER" ? (
        <>
          <SummaryStrip label={summary.label} items={summary.items} />
          <RecentRecipesPanel
            recipes={data.recipes.recent}
            isLoading={data.recipes.recentLoading}
            error={data.recipes.recentError}
            onRetry={data.refreshAll}
          />
          <BrandOperationsSection
            mode="recipes"
            rows={data.recipes.byBrand}
            brandsLoading={data.brandsLoading}
            brandsError={data.brandsError}
            onRetry={data.refreshAll}
          />
        </>
      ) : lineClear ? (
        calmLayout
      ) : (
        kitchenLayout
      )}

      {role === "SUPERADMIN" && userId ? <AccountSecurityCard userId={userId} /> : null}
    </div>
  );
}

export default function WorkspacePage({ userId, firstName, role }: WorkspacePageProps) {
  if (!isWebRole(role)) {
    return (
      <section className="w-full space-y-4 motion-safe:animate-page-in">
        <PageTitle>Workspace</PageTitle>
        <div className="rounded-xl border border-hairline bg-card px-5 py-4 text-sm text-danger-ink">
          Your role does not have access to the Management Workspace.
        </div>
      </section>
    );
  }

  return <AuthorizedWorkspace userId={userId} firstName={firstName} role={role} />;
}
