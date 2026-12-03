// @vitest-environment jsdom
import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, test, vi } from "vitest";
import { Table, TableBody } from "@/components/ui/table";
import { ROLE_LABEL, type StaffMember } from "../../utils/staff";
import StaffRow from "./staff-row";

const member: StaffMember = {
  id: "b6acd2dc-24bd-4b91-8d13-b2f2db76ed16",
  name: "Maria Santos",
  firstName: "Maria",
  lastName: "Santos",
  username: "maria",
  role: ROLE_LABEL.CASHIER_STAFF,
  roleCode: "CASHIER_STAFF",
  status: "active",
  createdAt: "Jan 1, 2025, 8:00 AM",
  modifiedAt: "Jan 1, 2025, 8:00 AM",
};

function renderRow(props: Partial<Parameters<typeof StaffRow>[0]> = {}) {
  const handlers = { onView: vi.fn(), onEdit: vi.fn(), onDeactivate: vi.fn() };
  render(
    <Table>
      <TableBody>
        <StaffRow member={member} {...handlers} {...props} />
      </TableBody>
    </Table>,
  );
  return { ...handlers, row: within(screen.getByRole("row")) };
}

test("offers view, edit and deactivate on an active account, each naming the person", async () => {
  const { row, onView, onEdit, onDeactivate } = renderRow();

  await userEvent.click(row.getByRole("button", { name: "View Maria Santos" }));
  await userEvent.click(row.getByRole("button", { name: "Edit Maria Santos" }));
  await userEvent.click(row.getByRole("button", { name: "Deactivate Maria Santos" }));

  expect(onView).toHaveBeenCalledWith(member);
  expect(onEdit).toHaveBeenCalledWith(member);
  expect(onDeactivate).toHaveBeenCalledWith(member);
});

test("only lets an inactive account be viewed, since the API can't change it", () => {
  const { row } = renderRow({ member: { ...member, status: "inactive" } });

  expect(row.getAllByRole("button").map((button) => button.getAttribute("aria-label"))).toEqual(["View Maria Santos"]);
});

test("never offers to deactivate your own account", () => {
  const { row } = renderRow({ isSelf: true });

  expect(row.getByRole("button", { name: "Edit Maria Santos" })).toBeInTheDocument();
  expect(row.queryByRole("button", { name: /^Deactivate/ })).not.toBeInTheDocument();
});
