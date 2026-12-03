// @vitest-environment jsdom
import { render, screen } from "@testing-library/react";
import { describe, expect, test, vi } from "vitest";
import IngredientList from "../molecules/ingredient-list";
import StepList from "../molecules/step-list";
import UsedByList from "../molecules/used-by-list";
import RecipeHistory from "./recipe-history";
import { RecipeDetailSkeleton, RecipeFormSkeleton, RecipesPageSkeleton } from "./recipe-skeletons";

vi.mock("next/link", () => ({
  default: ({ href, children, ...rest }: { href: string; children: React.ReactNode }) => (
    <a href={href} {...rest}>
      {children}
    </a>
  ),
}));

describe("Recipes skeleton loading states", () => {
  test("RecipesPageSkeleton renders an accessible busy table shell with real column headers", () => {
    render(<RecipesPageSkeleton />);
    expect(screen.getByRole("heading", { name: "Recipes" })).toBeInTheDocument();
    expect(screen.getByRole("table", { name: "Recipes" })).toBeInTheDocument();
    expect(screen.getByRole("columnheader", { name: "Recipe" })).toBeInTheDocument();
    expect(screen.getByRole("columnheader", { name: "Brand" })).toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent("Loading recipes…");
  });

  test("RecipeDetailSkeleton renders BackLink, busy region, and section placeholders", () => {
    render(<RecipeDetailSkeleton />);
    expect(screen.getByRole("link", { name: /Recipes/i })).toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent("Loading recipe…");
  });

  test("RecipeFormSkeleton renders both standalone and bare variants", () => {
    const { rerender } = render(<RecipeFormSkeleton title="Edit recipe" />);
    expect(screen.getByRole("heading", { name: "Edit recipe" })).toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent("Loading recipe…");

    rerender(<RecipeFormSkeleton bare label="Loading brands…" />);
    expect(screen.queryByRole("heading", { name: "Edit recipe" })).not.toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent("Loading brands…");
  });

  test("recipe panels render content-shaped skeletons instead of plain text while loading", () => {
    render(
      <>
        <IngredientList ingredients={[]} notice={{ kind: "loading", text: "Loading ingredients…" }} />
        <StepList steps={[]} notice={{ kind: "loading", text: "Loading steps…" }} />
        <UsedByList items={[]} menuHref="/dashboard/menu" notice={{ kind: "loading", text: "Loading menu items…" }} />
        <RecipeHistory versions={[]} notice={{ kind: "loading", text: "Loading history…" }} />
      </>,
    );

    const statuses = screen.getAllByRole("status").map((el) => el.textContent);
    expect(statuses).toEqual([
      "Loading ingredients…",
      "Loading steps…",
      "Loading menu items…",
      "Loading history…",
    ]);
  });
});
