// @vitest-environment jsdom
import { render, screen } from "@testing-library/react";
import { describe, expect, test, vi } from "vitest";
import BrandFilter from "../molecules/brand-filter";
import MenuItemDetailModal from "./menu-item-detail-modal";
import { MenuPageSkeleton } from "./menu-skeletons";

describe("Menu items skeleton loading states", () => {
  test("MenuPageSkeleton renders an accessible busy shell with the Menu & availability heading", () => {
    render(<MenuPageSkeleton />);
    expect(screen.getByRole("heading", { name: "Menu & availability" })).toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent("Loading menu items…");
  });

  test("BrandFilter shows placeholder chips while brands are still loading", () => {
    const { container } = render(
      <BrandFilter brands={[]} value={undefined} onChange={vi.fn()} loading />,
    );
    expect(screen.getByRole("button", { name: "All brands" })).toBeInTheDocument();
    expect(container.querySelectorAll("span[aria-hidden='true'].rounded-full")).toHaveLength(3);
  });

  test("MenuItemDetailModal renders a content-shaped skeleton while a deep-linked item loads", () => {
    render(
      <MenuItemDetailModal
        item={null}
        open
        loading
        onOpenChange={vi.fn()}
        onAvailabilityChange={vi.fn()}
      />,
    );
    expect(screen.getByRole("dialog")).toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent("Loading menu item…");
  });
});
