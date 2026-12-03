// @vitest-environment jsdom
import { fireEvent, render, screen } from "@testing-library/react";
import type { ReactNode } from "react";
import { describe, expect, test, vi } from "vitest";
import type { MenuBrand } from "@/src/features/menu/utils/menu";
import type { Modifier, ModifierUse } from "../../utils/modifiers";
import UsedOnList from "./used-on-list";

vi.mock("next/link", () => ({
  default: ({ href, children, ...rest }: { href: string; children: ReactNode } & Record<string, unknown>) => (
    <a href={href} {...rest}>
      {children}
    </a>
  ),
}));

const GC: MenuBrand = { id: "b-gc", code: "GC", name: "Gamcheon", accent: "#3D5A80" };
const KK: MenuBrand = { id: "b-kk", code: "KK", name: "King Kungs Kafé", accent: "#5C4033" };

const MODIFIER: Modifier = {
  id: "mod-cheese",
  code: "MOD-ADD-CHEESE",
  name: "Add cheese",
  description: "Extra melted cheese",
  active: true,
  createdAt: "2026-12-02T00:00:00.000Z",
  modifiedAt: "2026-12-02T00:00:00.000Z",
  useCount: 3,
};

const USES: ModifierUse[] = [
  { id: "u-1", itemName: "Beef Bulgogi Rice Bowl", itemCode: "GC-BEEF-BULGOGI", brand: GC, price: 35, itemActive: true },
  { id: "u-2", itemName: "Cheese Buldak Rice Bowl", itemCode: "GC-CHEESE-BULDAK", brand: GC, price: 35, itemActive: true },
  { id: "u-3", itemName: "Cheesy Chicken Katsu", itemCode: "KK-CHEESY-CHICKEN-KATSU", brand: KK, price: 35, itemActive: true },
];

describe("UsedOnList", () => {
  test("groups multi-brand uses into collapsed brand triggers with inline item counts and toggles open on click", () => {
    render(<UsedOnList modifier={MODIFIER} uses={USES} brands={[GC, KK]} />);

    const gcToggle = screen.getByRole("button", { name: /Gamcheon/i });
    const kkToggle = screen.getByRole("button", { name: /King Kungs Kafé/i });

    expect(gcToggle).toHaveTextContent("2 items");
    expect(kkToggle).toHaveTextContent("1 item");
    expect(gcToggle).toHaveAttribute("aria-expanded", "false");
    expect(kkToggle).toHaveAttribute("aria-expanded", "false");

    const gcPanel = document.getElementById(gcToggle.getAttribute("aria-controls")!);
    expect(gcPanel).toHaveAttribute("inert");

    fireEvent.click(gcToggle);
    expect(gcToggle).toHaveAttribute("aria-expanded", "true");
    expect(gcPanel).not.toHaveAttribute("inert");
    expect(screen.getByText("Beef Bulgogi Rice Bowl")).toBeInTheDocument();

    fireEvent.click(gcToggle);
    expect(gcToggle).toHaveAttribute("aria-expanded", "false");
    expect(gcPanel).toHaveAttribute("inert");
  });

  test("expands a single-brand group by default while keeping it collapsible", () => {
    const singleUse = [USES[2]];
    render(<UsedOnList modifier={{ ...MODIFIER, useCount: 1 }} uses={singleUse} brands={[GC, KK]} />);

    const kkToggle = screen.getByRole("button", { name: /King Kungs Kafé/i });
    expect(kkToggle).toHaveTextContent("1 item");
    expect(kkToggle).toHaveAttribute("aria-expanded", "true");

    fireEvent.click(kkToggle);
    expect(kkToggle).toHaveAttribute("aria-expanded", "false");
  });
});
