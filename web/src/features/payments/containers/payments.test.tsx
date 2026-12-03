// @vitest-environment jsdom
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { useSyncExternalStore } from "react";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { server } from "@/tests/mocks/server";
import PaymentsPage from "./payments";

const PAYMENT_ID = "77777777-7777-4777-8777-777777777777";
const ORDER_ID = "88888888-8888-4888-8888-888888888888";
const USER_ID = "12121212-1212-4121-8121-121212121212";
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

const PAYMENT_RECORD = {
  payment_id: PAYMENT_ID,
  order_id: ORDER_ID,
  received_by_id: USER_ID,
  received_by_name: "Ana Reyes",
  order_code: "ORD-00099",
  order_channel: "DINE_IN" as const,
  payment_method: "CASH" as const,
  payment_reference: null,
  amount: "320.00",
  amount_tendered: "500.00",
  paid_at: "2026-12-02T09:00:00.000Z",
  created_at: "2026-12-02T09:00:00.000Z",
  refunded_at: null,
  refund_reason: null,
  refunded_by_name: null,
};

function renderPage(initialQuery = "") {
  window.history.replaceState(null, "", initialQuery ? `/dashboard/payments?${initialQuery}` : "/dashboard/payments");
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <PaymentsPage />
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  originalReplaceState = window.history.replaceState.bind(window.history);
  window.history.replaceState = ((data: unknown, unused: string, url?: string | URL | null) => {
    originalReplaceState(data, unused, url);
    for (const listener of listeners) listener();
  }) as typeof window.history.replaceState;
  window.history.replaceState(null, "", "/dashboard/payments");
});

afterEach(() => {
  window.history.replaceState = originalReplaceState;
  window.history.replaceState(null, "", "/");
  cachedSearch = "";
  cachedParams = new URLSearchParams();
});

describe("PaymentsPage ?payment= URL query", () => {
  test("deep-linking ?payment=<uuid> loads the payment via GET /api/payments/:id and closing removes only payment", async () => {
    server.use(
      http.get("*/api/payments", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 15, total: 0, totalPages: 1, summary: { amount: "0", by_method: [] } },
        }),
      ),
      http.get(`*/api/payments/${PAYMENT_ID}`, () => HttpResponse.json(PAYMENT_RECORD)),
      http.get(`*/api/orders/${ORDER_ID}`, () => HttpResponse.json({ message: "Not found" }, { status: 404 })),
    );

    renderPage(`dates=all&payment=${PAYMENT_ID}`);

    const dialog = await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(await screen.findByText(/ORD-00099/, undefined, { timeout: 3000 })).toBeInTheDocument();
    expect(dialog).toHaveTextContent(PAYMENT_ID);

    fireEvent.click(screen.getByRole("button", { name: "Close" }));
    await waitFor(() => {
      const params = new URLSearchParams(window.location.search);
      expect(params.get("payment")).toBeNull();
      expect(params.get("dates")).toBe("all");
    });
  });

  test("shows an error alert when ?payment= does not exist", async () => {
    server.use(
      http.get("*/api/payments", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 15, total: 0, totalPages: 1, summary: { amount: "0", by_method: [] } },
        }),
      ),
      http.get(`*/api/payments/${MISSING_ID}`, () => HttpResponse.json({ message: "Not found" }, { status: 404 })),
    );

    renderPage(`dates=all&payment=${MISSING_ID}`);
    expect(await screen.findByRole("alert", undefined, { timeout: 3000 })).toHaveTextContent("Payment not found.");
  });
});
