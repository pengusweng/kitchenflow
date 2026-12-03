// @vitest-environment jsdom
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { useSyncExternalStore } from "react";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { PinContext } from "@/src/features/pin/hooks/usePin";
import { server } from "@/tests/mocks/server";
import BrandsPage from "./brands";

const BRAND_ID = "11111111-1111-4111-8111-111111111111";
const MISSING_ID = "99999999-9999-4999-8999-999999999999";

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

vi.mock("next/image", () => ({
  default: ({ alt = "", src }: { alt?: string; src: string | { src: string } }) => (
    // eslint-disable-next-line @next/next/no-img-element
    <img alt={alt} src={typeof src === "string" ? src : src.src} />
  ),
}));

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

const BRAND_RECORD = {
  brand_id: BRAND_ID,
  code: "GC",
  name: "Good Coffee",
  logo_url: null,
  is_active: true,
  created_at: "2026-12-01T08:00:00.000Z",
  modified_at: "2026-12-01T08:00:00.000Z",
};

const BRANDS_PAGE = {
  data: [BRAND_RECORD],
  meta: {
    page: 1,
    limit: 15,
    total: 1,
    totalPages: 1,
    counts: { all: 1, active: 1, inactive: 0 },
  },
};

function renderPage(initialQuery = "") {
  window.history.replaceState(null, "", initialQuery ? `/dashboard/brands?${initialQuery}` : "/dashboard/brands");
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <PinContext.Provider value={{ withPin: async (fn) => fn("123456"), isPrompting: false }}>
        <BrandsPage />
      </PinContext.Provider>
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  originalReplaceState = window.history.replaceState.bind(window.history);
  window.history.replaceState = ((data: unknown, unused: string, url?: string | URL | null) => {
    originalReplaceState(data, unused, url);
    for (const listener of listeners) listener();
  }) as typeof window.history.replaceState;
  window.history.replaceState(null, "", "/dashboard/brands");
});

afterEach(() => {
  window.history.replaceState = originalReplaceState;
  window.history.replaceState(null, "", "/");
  cachedSearch = "";
  cachedParams = new URLSearchParams();
});

describe("BrandsPage URL query state", () => {
  test("reads ?status and ?q from the URL and sends them to GET /api/brands", async () => {
    const received: URLSearchParams[] = [];
    server.use(
      http.get("*/api/brands", ({ request }) => {
        received.push(new URL(request.url).searchParams);
        return HttpResponse.json(BRANDS_PAGE);
      }),
    );

    renderPage("status=inactive&q=coffee");

    expect(await screen.findByText("Good Coffee")).toBeInTheDocument();
    await waitFor(() => {
      const last = received[received.length - 1];
      expect(last?.get("status")).toBe("inactive");
      expect(last?.get("search")).toBe("coffee");
    });
  });

  test("deep-linking ?brand=<uuid> loads the brand and closing removes it from the URL", async () => {
    server.use(
      http.get("*/api/brands", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 15, total: 0, totalPages: 1, counts: { all: 0, active: 0, inactive: 0 } },
        }),
      ),
      http.get(`*/api/brands/${BRAND_ID}`, () => HttpResponse.json(BRAND_RECORD)),
    );

    renderPage(`brand=${BRAND_ID}`);

    const dialog = await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(await screen.findByText("Good Coffee", undefined, { timeout: 3000 })).toBeInTheDocument();
    expect(dialog).toHaveTextContent(BRAND_ID);

    fireEvent.click(screen.getByRole("button", { name: "Close" }));
    await waitFor(() => {
      expect(new URLSearchParams(window.location.search).get("brand")).toBeNull();
    });
  });

  test("shows an error alert when ?brand= is not found", async () => {
    server.use(
      http.get("*/api/brands", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 15, total: 0, totalPages: 1, counts: { all: 0, active: 0, inactive: 0 } },
        }),
      ),
      http.get(`*/api/brands/${MISSING_ID}`, () => HttpResponse.json({ message: "Brand not found." }, { status: 404 })),
    );

    renderPage(`brand=${MISSING_ID}`);
    expect(await screen.findByRole("alert", undefined, { timeout: 3000 })).toHaveTextContent("Brand not found.");
  });
});
