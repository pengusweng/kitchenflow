import {
  BookOpen,
  Clock,
  House,
  ReceiptText,
  ShieldCheck,
  ShoppingBag,
  SlidersHorizontal,
  Soup,
  Store,
  Users,
  type LucideIcon,
} from "lucide-react";
import {
  AUDIT_ROLES,
  BRAND_ROLES,
  KITCHEN_ROLES,
  MODIFIER_ROLES,
  ORDER_ROLES,
  PAYMENT_ROLES,
  STAFF_ACCOUNT_ROLES,
} from "@/src/features/auth/utils/webRoles";

export type NavItem = {
  label: string;
  href: string;
  icon: LucideIcon;
  count?: number;
  /** Only these roles see the link; omit for every web role. */
  roles?: ReadonlySet<string>;
};

export type NavGroup = {
  label?: string;
  items: NavItem[];
};

// Grouped by how often a manager reaches for them: what's happening today, what
// the stores sell (changed now and then), and who may do what (rarely).
export const NAV_GROUPS: NavGroup[] = [
  {
    label: "Today",
    items: [
      { label: "Workspace", href: "/dashboard", icon: House },
      { label: "Orders", href: "/dashboard/orders", icon: ShoppingBag, roles: ORDER_ROLES },
      { label: "Payments", href: "/dashboard/payments", icon: ReceiptText, roles: PAYMENT_ROLES },
      { label: "Kitchen overview", href: "/dashboard/kitchen-overview", icon: Clock, roles: KITCHEN_ROLES },
    ],
  },
  {
    label: "Catalogue",
    items: [
      { label: "Menu & availability", href: "/dashboard/menu", icon: Soup },
      { label: "Recipes", href: "/dashboard/recipes", icon: BookOpen },
      { label: "Modifiers", href: "/dashboard/modifiers", icon: SlidersHorizontal, roles: MODIFIER_ROLES },
      { label: "Brands", href: "/dashboard/brands", icon: Store, roles: BRAND_ROLES },
    ],
  },
  {
    label: "Admin",
    items: [
      { label: "Staff accounts", href: "/dashboard/staff", icon: Users, roles: STAFF_ACCOUNT_ROLES },
      { label: "Audit history", href: "/dashboard/audit-history", icon: ShieldCheck, roles: AUDIT_ROLES },
    ],
  },
];

/** The menu as a given role sees it: hidden links removed, then empty groups dropped. */
export function navGroupsFor(role: string): NavGroup[] {
  return NAV_GROUPS.map((group) => ({
    ...group,
    items: group.items.filter((item) => !item.roles || item.roles.has(role)),
  })).filter((group) => group.items.length > 0);
}
