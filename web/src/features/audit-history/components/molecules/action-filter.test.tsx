// @vitest-environment jsdom
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { useState } from "react";
import { expect, test, vi } from "vitest";
import ActionFilter from "./action-filter";

// Base UI sets pointer-events: none on the outer menu while a submenu is open
// (so moving across it doesn't close the submenu); jsdom never lifts it.
const tick = (name: string) =>
  screen
    .findByRole("menuitemcheckbox", { name })
    .then((item) => userEvent.setup({ pointerEventsCheck: 0 }).click(item));

function Harness({ onChange }: { onChange: (actions: string[]) => void }) {
  const [actions, setActions] = useState<string[]>([]);
  return (
    <ActionFilter
      value={actions}
      onChange={(next) => {
        setActions(next);
        onChange(next);
      }}
    />
  );
}

test("shows only categories at first, then a category's actions, and keeps several ticked", async () => {
  const onChange = vi.fn();
  const user = userEvent.setup();
  render(<Harness onChange={onChange} />);

  await user.click(screen.getByRole("button", { name: "Filter by action: All actions" }));
  expect(await screen.findByRole("menuitem", { name: "Brands" })).toBeInTheDocument();
  expect(screen.queryByRole("menuitemcheckbox", { name: "Created brand" })).not.toBeInTheDocument();

  await user.click(await screen.findByRole("menuitem", { name: "Brands" }));
  await tick("Created brand");
  expect(onChange).toHaveBeenLastCalledWith(["BRAND_CREATED"]);

  // Still open: tick a second action from the same category.
  await tick("Updated brand");
  expect(onChange).toHaveBeenLastCalledWith(["BRAND_CREATED", "BRAND_UPDATED"]);
  expect(screen.getByRole("menuitemcheckbox", { name: "Updated brand" })).toHaveAttribute("aria-checked", "true");
});

test("ticks or clears a whole category at once", async () => {
  const onChange = vi.fn();
  const user = userEvent.setup();
  render(<Harness onChange={onChange} />);

  await user.click(screen.getByRole("button", { name: /Filter by action/ }));
  await user.click(await screen.findByRole("menuitem", { name: "Brands" }));
  await tick("All brands");
  expect(onChange).toHaveBeenLastCalledWith(["BRAND_CREATED", "BRAND_UPDATED", "BRAND_DEACTIVATED"]);

  await tick("All brands");
  expect(onChange).toHaveBeenLastCalledWith([]);
});
