
import { expect, test } from "vitest";
import { navGroupsFor } from "./navItems";

test.each([
  ["SUPERADMIN", ["Brands", "Modifiers", "Staff accounts"]],
  ["RECIPE_MANAGER", ["Modifiers"]],
  ["SUPERVISOR", []],
] as const)("shows the expected management links for %s", (role, expected) => {
  const labels = navGroupsFor(role).flatMap((group) => group.items.map((item) => item.label));
  const managementLinks = labels.filter((label) =>
    ["Brands", "Modifiers", "Staff accounts"].includes(label)
  );

  expect(labels).toContain("Workspace");
  expect(managementLinks.sort()).toEqual(expected);
});

test("keeps the operations links in order and drops empty groups for a supervisor", () => {
  const groups = navGroupsFor("SUPERVISOR");

  expect(groups.map((group) => group.label ?? "Workspace")).toEqual([
    "Workspace",
    "Operations",
    "Administration",
  ]);

  expect(groups[0].items.map(({ label, href }) => [label, href])).toEqual([
    ["Workspace", "/dashboard"],
  ]);

  expect(groups[1].items.map(({ label, href }) => [label, href])).toEqual([
    ["Orders", "/dashboard/orders"],
    ["Payments", "/dashboard/payments"],
    ["Menu & availability", "/dashboard/menu"],
    ["Kitchen overview", "/dashboard/kitchen-overview"],
  ]);

  expect(groups[2].items.map(({ label, href }) => [label, href])).toEqual([
    ["Recipes", "/dashboard/recipes"],
  ]);
});

test("hides every role-gated link for an unknown role", () => {
  const labels = navGroupsFor("UNKNOWN").flatMap((group) => group.items.map((item) => item.label));

  expect(labels).toEqual([
    "Workspace",
    "Menu & availability",
    "Recipes",
  ]);
});

test.each([
  ["SUPERADMIN", true],
  ["SUPERVISOR", true],
  ["RECIPE_MANAGER", false],
  ["KITCHEN_HEAD", false],
] as const)("shows Payments to %s: %s", (role, visible) => {
  const labels = navGroupsFor(role).flatMap((group) => group.items.map((item) => item.label));

  expect(labels.includes("Payments")).toBe(visible);
});

// Every link a role sees opens a page its API serves, never one that can only say "forbidden".
test.each([
  ["SUPERADMIN", ["Orders", "Payments", "Kitchen overview", "Audit history"]],
  ["SUPERVISOR", ["Orders", "Payments", "Kitchen overview"]],
  ["KITCHEN_HEAD", ["Kitchen overview"]],
  ["RECIPE_MANAGER", []],
] as const)("shows %s only the operational pages its role can read", (role, expected) => {
  const labels = navGroupsFor(role).flatMap((group) => group.items.map((item) => item.label));
  const gated = labels.filter((label) =>
    ["Orders", "Payments", "Kitchen overview", "Audit history"].includes(label)
  );

  expect(gated).toEqual(expected);
});
