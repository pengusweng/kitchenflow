// @vitest-environment jsdom
import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, test, vi } from "vitest";
import { Table, TableBody } from "@/components/ui/table";
import type { Brand } from "../../utils/brands";
import BrandRow from "./brand-row";

const brand: Brand = {
  id: "4f0c1f6e-8f5e-4f61-9f3a-6c1b2b7d9a10",
  code: "KKFC",
  name: "King Kong Fried Chicken",
  logoUrl: null,
  status: "active",
  createdAt: "Jan 1, 2025, 8:00 AM",
  modifiedAt: "Jan 1, 2025, 8:00 AM",
};

function renderRow(props: Partial<Parameters<typeof BrandRow>[0]> = {}) {
  const handlers = { onView: vi.fn(), onEdit: vi.fn(), onDeactivate: vi.fn() };
  render(
    <Table>
      <TableBody>
        <BrandRow brand={brand} {...handlers} {...props} />
      </TableBody>
    </Table>,
  );
  return { ...handlers, row: within(screen.getByRole("row")) };
}

test("offers view, edit and deactivate on an active brand, each naming it", async () => {
  const { row, onView, onEdit, onDeactivate } = renderRow();

  await userEvent.click(row.getByRole("button", { name: `View ${brand.name}` }));
  await userEvent.click(row.getByRole("button", { name: `Edit ${brand.name}` }));
  await userEvent.click(row.getByRole("button", { name: `Deactivate ${brand.name}` }));

  expect(onView).toHaveBeenCalledWith(brand);
  expect(onEdit).toHaveBeenCalledWith(brand);
  expect(onDeactivate).toHaveBeenCalledWith(brand);
});

test("only lets an inactive brand be viewed, since the API can't change it", () => {
  const { row } = renderRow({ brand: { ...brand, status: "inactive" } });

  expect(row.getAllByRole("button").map((button) => button.getAttribute("aria-label"))).toEqual([`View ${brand.name}`]);
});
