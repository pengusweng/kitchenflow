// @vitest-environment jsdom
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { server } from "@/tests/mocks/server";
import KitchenOverviewPage from "./kitchen-overview";

const TICKET_ID = "2bc7779e-a5f1-4026-80bb-3ab4342f5b7b";

let currentParams = new URLSearchParams();

vi.mock("next/navigation", () => ({
  useSearchParams: () => currentParams,
}));

class MockEventSource {
  static CONNECTING = 0;
  static OPEN = 1;
  static CLOSED = 2;
  readyState = MockEventSource.CONNECTING;
  onopen: (() => void) | null = null;
  onmessage: ((event: MessageEvent<string>) => void) | null = null;
  onerror: (() => void) | null = null;
  close() {
    this.readyState = MockEventSource.CLOSED;
  }
}

function renderPage() {
  const client = new QueryClient({
    defaultOptions: { queries: { retry: false } },
  });
  return render(
    <QueryClientProvider client={client}>
      <KitchenOverviewPage />
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  vi.stubGlobal("EventSource", MockEventSource);
});

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("KitchenOverviewPage deep-linked ticket", () => {
  test("loads a handed-over ticket from an earlier day via GET /api/kitchen-ticket/:id", async () => {
    currentParams = new URLSearchParams({ ticket: TICKET_ID });
    server.use(
      http.get("*/api/kitchen-ticket/date/:day", () => HttpResponse.json([])),
      http.get(`*/api/kitchen-qc/ticket/${TICKET_ID}`, () => HttpResponse.json([])),
      http.get(`*/api/kitchen-ticket/${TICKET_ID}`, () =>
        HttpResponse.json({
          kitchen_ticket_id: TICKET_ID,
          order_code: "ORD-00001",
          ticket_number: "T-001",
          status: "HANDED_OVER",
          order_channel: "DINE_IN",
          order_confirmed_at: "2026-12-02T15:24:46.000Z",
          qc_failure_count: 0,
          acknowledged_at: "2026-12-02T15:24:55.000Z",
          preparation_started_at: "2026-12-02T15:24:57.000Z",
          ready_at: "2026-12-02T15:25:04.000Z",
          handed_over_at: "2026-12-02T15:25:05.000Z",
          created_at: "2026-12-02T15:24:46.000Z",
          order_items: [
            {
              order_item_id: "item-1",
              item_name: "Chicken Inasal Paa with Rice",
              quantity: 2,
              notes: "No onions",
              modifiers: [{ modifier_name: "Add egg" }],
            },
          ],
        }),
      ),
    );

    renderPage();

    const dialog = await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(await screen.findByText("Ticket T-001", undefined, { timeout: 3000 })).toBeInTheDocument();
    expect(dialog).toHaveTextContent("Order ORD-00001");
    expect(dialog).toHaveTextContent("Handed over");
    expect(dialog).toHaveTextContent("Chicken Inasal Paa with Rice");
    expect(dialog).toHaveTextContent("Add egg");
  });

  test("shows an error message instead of a blank modal when the ticket does not exist", async () => {
    currentParams = new URLSearchParams({ ticket: TICKET_ID });
    server.use(
      http.get("*/api/kitchen-ticket/date/:day", () => HttpResponse.json([])),
      http.get(`*/api/kitchen-qc/ticket/${TICKET_ID}`, () => HttpResponse.json([])),
      http.get(`*/api/kitchen-ticket/${TICKET_ID}`, () =>
        HttpResponse.json({ message: "Kitchen ticket not found." }, { status: 404 }),
      ),
    );

    renderPage();

    expect(await screen.findByRole("alert", undefined, { timeout: 3000 })).toHaveTextContent("Kitchen ticket not found.");
  });
});
