import { describe, expect, test } from "vitest";
import type { AuditLog } from "../schemas/auditLogSchema";
import { ACTION_OPTIONS, actionsSummary, orderActions, toAuditEntry } from "./audit";

function log(before: AuditLog["before_data"], after: AuditLog["after_data"], entity_type = "users"): AuditLog {
  return {
    audit_log_id: "00000000-0000-4000-8000-000000000001",
    actor_id: null,
    action: "USER_UPDATED",
    entity_type,
    entity_id: "00000000-0000-4000-8000-000000000002",
    outcome: "SUCCESS",
    reason: null,
    before_data: before,
    after_data: after,
    request_id: null,
    created_at: "2026-11-30T03:00:00.000Z",
    actor: null,
  };
}

test.each([
  ["a menu item by name", { name: "Spicy Bulgogi Bowl", price: "185" }, "Spicy Bulgogi Bowl"],
  ["a staff account by full name", { first_name: "Juan", last_name: "Dela Cruz", username: "juan" }, "Juan Dela Cruz"],
  ["an order by code", { order_code: "GC-00104", status: "CONFIRMED" }, "GC-00104"],
  ["nothing when the snapshot has no name", { menu_item_id: "x", price: "185" }, null],
])("names %s", (_case, snapshot, expected) => {
  expect(toAuditEntry(log(null, snapshot)).target).toBe(expected);
});

test("names a deactivated record from what it was before", () => {
  expect(toAuditEntry(log({ name: "Gamcheon", is_active: true }, { is_active: false }, "brands")).target).toBe("Gamcheon");
});

describe("action filter helpers", () => {
  test("every recorded action fits in one request (the API takes up to 50)", () => {
    expect(ACTION_OPTIONS.flatMap((group) => group.actions).length).toBeLessThanOrEqual(50);
  });

  test("orders a selection by the catalog and drops repeats, so the same pick makes the same request", () => {
    expect(orderActions(["ORDER_CANCELLED", "BRAND_CREATED", "ORDER_CANCELLED", "AUTH_LOGIN"])).toEqual([
      "AUTH_LOGIN",
      "BRAND_CREATED",
      "ORDER_CANCELLED",
    ]);
  });

  test.each([
    [[], "All actions"],
    [["USER_UPDATED"], "Updated staff account"],
    [["BRAND_CREATED", "BRAND_UPDATED", "BRAND_DEACTIVATED"], "All brands"],
    [["BRAND_CREATED", "ORDER_CANCELLED"], "2 actions"],
  ])("summarises %j as %s", (codes, summary) => {
    expect(actionsSummary(codes)).toBe(summary);
  });
});
