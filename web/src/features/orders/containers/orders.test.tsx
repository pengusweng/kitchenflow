// @vitest-environment jsdom
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { useSyncExternalStore } from "react";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { server } from "@/tests/mocks/server";
import OrdersPage from "./orders";

const ORDER_ID = "55555555-5555-4555-8555-555555555555";
const ITEM_ID = "66666666-6666-4666-8666-666666666666";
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

vi.mock("next/navigation", () => ({
  useRouter: () => ({ push: vi.fn() }),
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

const ORDER_DETAIL = {
  order_id: ORDER_ID,
  order_code: "ORD-00042",
  order_date: "2026-12-02T00:00:00.000Z",
  order_channel: "DINE_IN" as const,
  status: "COMPLETED" as const,
  payment_status: "UNPAID" as const,
  table_reference: "T4",
  total: "250.00",
  external_order_reference: null,
  notes: null,
  cancellation_reason: null,
  confirmed_at: "2026-12-02T08:05:00.000Z",
  completed_at: "2026-12-02T08:20:00.000Z",
  cancelled_at: null,
  voided_at: null,
  created_at: "2026-12-02T08:00:00.000Z",
  order_items_order: [
    {
      order_item_id: ITEM_ID,
      item_name: "Chicken Katsu",
      quantity: 1,
      unit_price: "250.00",
      notes: null,
      order_item_modifiers_order_item: [],
    },
  ],
  kitchen_tickets_order: null,
};

function renderPage(initialQuery = "") {
  window.history.replaceState(null, "", initialQuery ? `/dashboard/orders?${initialQuery}` : "/dashboard/orders");
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <OrdersPage />
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  originalReplaceState = window.history.replaceState.bind(window.history);
  window.history.replaceState = ((data: unknown, unused: string, url?: string | URL | null) => {
    originalReplaceState(data, unused, url);
    for (const listener of listeners) listener();
  }) as typeof window.history.replaceState;
  window.history.replaceState(null, "", "/dashboard/orders");
});

afterEach(() => {
  window.history.replaceState = originalReplaceState;
  window.history.replaceState(null, "", "/");
  cachedSearch = "";
  cachedParams = new URLSearchParams();
});

describe("OrdersPage ?order= URL query", () => {
  test("deep-linking ?order=<uuid> loads the order detail and closing removes only order", async () => {
    server.use(
      http.get("*/api/orders", () =>
        HttpResponse.json({
          data: [],
          meta: {
            page: 1,
            limit: 15,
            total: 0,
            totalPages: 1,
            counts: { all: 0, DRAFT: 0, CONFIRMED: 0, PREPARING: 0, COMPLETED: 0, CANCELLED: 0, VOIDED: 0 },
          },
        }),
      ),
      http.get(`*/api/orders/${ORDER_ID}`, () => HttpResponse.json(ORDER_DETAIL)),
    );

    renderPage(`dates=all&order=${ORDER_ID}`);

    const dialog = await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(await screen.findByText("ORD-00042", undefined, { timeout: 3000 })).toBeInTheDocument();
    expect(dialog).toHaveTextContent("Chicken Katsu");

    fireEvent.click(screen.getByRole("button", { name: "Close" }));
    await waitFor(() => {
      const params = new URLSearchParams(window.location.search);
      expect(params.get("order")).toBeNull();
      expect(params.get("dates")).toBe("all");
    });
  });

  test("shows an error alert when ?order= does not exist", async () => {
    server.use(
      http.get("*/api/orders", () =>
        HttpResponse.json({
          data: [],
          meta: {
            page: 1,
            limit: 15,
            total: 0,
            totalPages: 1,
            counts: { all: 0, DRAFT: 0, CONFIRMED: 0, PREPARING: 0, COMPLETED: 0, CANCELLED: 0, VOIDED: 0 },
          },
        }),
      ),
      http.get(`*/api/orders/${MISSING_ID}`, () => HttpResponse.json({ message: "Not found" }, { status: 404 })),
    );

    renderPage(`dates=all&order=${MISSING_ID}`);
    expect(await screen.findByRole("alert", undefined, { timeout: 3000 })).toHaveTextContent("This order no longer exists.");
  });
});
