// @vitest-environment jsdom
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { useSyncExternalStore } from "react";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { server } from "@/tests/mocks/server";
import ModifiersPage from "./modifiers";

const BRAND_GC_ID = "11111111-1111-4111-8111-111111111111";
const BRAND_KK_ID = "22222222-2222-4222-8222-222222222222";
const MOD_CHEESE_ID = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const MOD_EGG_ID = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
const MENU_ITEM_ID = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
const USE_ID = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";

const listeners = new Set<() => void>();
let cachedSearch = "";
let cachedParams = new URLSearchParams();
let originalReplaceState: typeof window.history.replaceState;

function getSearchSnapshot() {
  const search = window.location.search;
  if (search !== cachedSearch) {
    cachedSearch = search;
    cachedParams = new URLSearchParams(search);
  }
  return cachedParams;
}

function notifySearchListeners() {
  for (const listener of listeners) listener();
}

vi.mock("next/navigation", () => ({
  useSearchParams: () =>
    useSyncExternalStore(
      (listener) => {
        listeners.add(listener);
        return () => listeners.delete(listener);
      },
      getSearchSnapshot,
      getSearchSnapshot,
    ),
}));

vi.mock("next/link", () => ({
  default: ({ href, children, ...rest }: { href: string; children: React.ReactNode }) => (
    <a href={href} {...rest}>
      {children}
    </a>
  ),
}));

const BRANDS_RESPONSE = {
  data: [
    {
      brand_id: BRAND_GC_ID,
      code: "GC",
      name: "Good Coffee",
      logo_url: null,
      is_active: true,
      created_at: "2026-12-01T08:00:00.000Z",
      modified_at: "2026-12-01T08:00:00.000Z",
    },
    {
      brand_id: BRAND_KK_ID,
      code: "KK",
      name: "King Kungs Kafé",
      logo_url: null,
      is_active: true,
      created_at: "2026-12-01T08:00:00.000Z",
      modified_at: "2026-12-01T08:00:00.000Z",
    },
  ],
  meta: {
    page: 1,
    limit: 100,
    total: 2,
    totalPages: 1,
    counts: { all: 2, active: 2, inactive: 0 },
  },
};

const CHEESE_RECORD = {
  modifier_id: MOD_CHEESE_ID,
  code: "MOD-ADD-CHEESE",
  name: "Add cheese",
  description: "Extra melted cheese",
  is_active: true,
  created_at: "2026-12-02T08:00:00.000Z",
  modified_at: "2026-12-02T08:00:00.000Z",
};

const CHEESE_LIST_RESPONSE = {
  data: [
    {
      ...CHEESE_RECORD,
      _count: { menu_item_modifiers_modifier: 1 },
    },
  ],
  meta: {
    page: 1,
    limit: 20,
    total: 1,
    totalPages: 1,
    counts: { all: 1, active: 1, inactive: 0 },
  },
};

const CHEESE_DETAIL_RESPONSE = {
  ...CHEESE_RECORD,
  menu_item_modifiers_modifier: [
    {
      menu_item_modifier_id: USE_ID,
      additional_price: "35.00",
      menu_item: {
        menu_item_id: MENU_ITEM_ID,
        brand_id: BRAND_KK_ID,
        code: "KK-CHICKEN-KATSU",
        name: "Chicken Katsu",
        is_active: true,
      },
    },
  ],
};

function renderPage(initialQuery = "") {
  window.history.replaceState(null, "", initialQuery ? `/dashboard/modifiers?${initialQuery}` : "/dashboard/modifiers");
  const client = new QueryClient({
    defaultOptions: { queries: { retry: false } },
  });
  return render(
    <QueryClientProvider client={client}>
      <ModifiersPage />
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  originalReplaceState = window.history.replaceState.bind(window.history);
  window.history.replaceState = ((data: unknown, unused: string, url?: string | URL | null) => {
    originalReplaceState(data, unused, url);
    notifySearchListeners();
  }) as typeof window.history.replaceState;
  window.history.replaceState(null, "", "/dashboard/modifiers");
});

afterEach(() => {
  window.history.replaceState = originalReplaceState;
  window.history.replaceState(null, "", "/");
  cachedSearch = "";
  cachedParams = new URLSearchParams();
});

describe("ModifiersPage URL query state", () => {
  test("reads ?brand, ?status, and ?q from the URL and queries GET /api/modifiers accordingly", async () => {
    const receivedParams: URLSearchParams[] = [];

    server.use(
      http.get("*/api/brands", () => HttpResponse.json(BRANDS_RESPONSE)),
      http.get("*/api/modifiers", ({ request }) => {
        receivedParams.push(new URL(request.url).searchParams);
        return HttpResponse.json(CHEESE_LIST_RESPONSE);
      }),
    );

    renderPage("brand=GC&status=inactive&q=cheese");

    expect(await screen.findByText("Add cheese")).toBeInTheDocument();
    await waitFor(() => {
      expect(receivedParams.length).toBeGreaterThan(0);
      const last = receivedParams[receivedParams.length - 1];
      expect(last.get("brand_id")).toBe(BRAND_GC_ID);
      expect(last.get("status")).toBe("inactive");
      expect(last.get("search")).toBe("cheese");
    });

    // Clear filters removes q, brand, and status from the URL.
    fireEvent.click(screen.getByRole("button", { name: "Clear filters" }));
    await waitFor(() => {
      expect(window.location.search).toBe("");
    });
  });

  test("deep-linking to ?modifier=<uuid> opens the detail modal and fetches GET /api/modifiers/:id", async () => {
    server.use(
      http.get("*/api/brands", () => HttpResponse.json(BRANDS_RESPONSE)),
      http.get("*/api/modifiers", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 20, total: 0, totalPages: 1, counts: { all: 0, active: 0, inactive: 0 } },
        }),
      ),
      http.get(`*/api/modifiers/${MOD_CHEESE_ID}`, () => HttpResponse.json(CHEESE_DETAIL_RESPONSE)),
    );

    renderPage(`modifier=${MOD_CHEESE_ID}`);

    const dialog = await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(await screen.findByText("Add cheese", undefined, { timeout: 3000 })).toBeInTheDocument();
    expect(dialog).toHaveTextContent("MOD-ADD-CHEESE");
    expect(dialog).toHaveTextContent("Extra melted cheese");
    expect(dialog).toHaveTextContent("King Kungs Kafé");

    fireEvent.click(screen.getByRole("button", { name: "Close" }));
    await waitFor(() => {
      expect(new URLSearchParams(window.location.search).get("modifier")).toBeNull();
    });
  });

  test("opening a modifier from the table writes ?modifier=<uuid> and closing removes only modifier", async () => {
    server.use(
      http.get("*/api/brands", () => HttpResponse.json(BRANDS_RESPONSE)),
      http.get("*/api/modifiers", () => HttpResponse.json(CHEESE_LIST_RESPONSE)),
      http.get(`*/api/modifiers/${MOD_CHEESE_ID}`, () => HttpResponse.json(CHEESE_DETAIL_RESPONSE)),
    );

    renderPage("status=all");

    const viewButton = await screen.findByRole("button", { name: "View Add cheese" });
    fireEvent.click(viewButton);

    await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(new URLSearchParams(window.location.search).get("modifier")).toBe(MOD_CHEESE_ID);
    expect(new URLSearchParams(window.location.search).get("status")).toBe("all");

    fireEvent.click(screen.getByRole("button", { name: "Close" }));
    await waitFor(() => {
      const params = new URLSearchParams(window.location.search);
      expect(params.get("modifier")).toBeNull();
      expect(params.get("status")).toBe("all");
    });
  });

  test("shows an error alert when ?modifier= does not exist or is invalid", async () => {
    server.use(
      http.get("*/api/brands", () => HttpResponse.json(BRANDS_RESPONSE)),
      http.get("*/api/modifiers", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 20, total: 0, totalPages: 1, counts: { all: 0, active: 0, inactive: 0 } },
        }),
      ),
      http.get(`*/api/modifiers/${MOD_EGG_ID}`, () =>
        HttpResponse.json({ message: "Modifier not found." }, { status: 404 }),
      ),
    );

    const { unmount } = renderPage(`modifier=${MOD_EGG_ID}`);
    expect(await screen.findByRole("alert", undefined, { timeout: 3000 })).toHaveTextContent("Modifier not found.");
    unmount();

    renderPage("modifier=not-a-uuid");
    expect(await screen.findByRole("alert", undefined, { timeout: 3000 })).toHaveTextContent("Modifier not found.");
  });
});
