// @vitest-environment jsdom
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { useSyncExternalStore } from "react";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { server } from "@/tests/mocks/server";
import AuditHistoryPage from "./audit-history";

const ENTRY_ID = "33333333-3333-4333-8333-333333333333";
const ACTOR_ID = "44444444-4444-4444-8444-444444444444";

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

const AUDIT_RECORD = {
  audit_log_id: ENTRY_ID,
  actor_id: ACTOR_ID,
  action: "USER_UPDATED",
  entity_type: "users",
  entity_id: ACTOR_ID,
  outcome: "SUCCESS" as const,
  reason: null,
  before_data: null,
  after_data: null,
  request_id: "req-123",
  created_at: "2026-12-02T08:00:00.000Z",
  actor: {
    username: "ana.reyes",
    first_name: "Ana",
    last_name: "Reyes",
    role: "SUPERADMIN" as const,
  },
};

const AUDIT_PAGE = {
  data: [AUDIT_RECORD],
  meta: {
    page: 1,
    limit: 15,
    total: 1,
    totalPages: 1,
    counts: { all: 1, SUCCESS: 1, DENIED: 0, FAILED: 0 },
  },
};

function renderPage(initialQuery = "") {
  window.history.replaceState(
    null,
    "",
    initialQuery ? `/dashboard/audit-history?${initialQuery}` : "/dashboard/audit-history",
  );
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <AuditHistoryPage />
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  originalReplaceState = window.history.replaceState.bind(window.history);
  window.history.replaceState = ((data: unknown, unused: string, url?: string | URL | null) => {
    originalReplaceState(data, unused, url);
    for (const listener of listeners) listener();
  }) as typeof window.history.replaceState;
  window.history.replaceState(null, "", "/dashboard/audit-history");
});

afterEach(() => {
  window.history.replaceState = originalReplaceState;
  window.history.replaceState(null, "", "/");
  cachedSearch = "";
  cachedParams = new URLSearchParams();
});

describe("AuditHistoryPage URL query state", () => {
  test("reads ?outcome, ?action, ?from, ?to, and ?q from the URL and clears them", async () => {
    const received: URLSearchParams[] = [];
    server.use(
      http.get("*/api/audit-logs", ({ request }) => {
        received.push(new URL(request.url).searchParams);
        return HttpResponse.json(AUDIT_PAGE);
      }),
    );

    renderPage("outcome=DENIED&action=USER_UPDATED,BRAND_UPDATED&from=2026-12-01&to=2026-12-02&q=ana");

    expect((await screen.findAllByText("Ana Reyes")).length).toBeGreaterThan(0);
    await waitFor(() => {
      const last = received[received.length - 1];
      expect(last?.get("outcome")).toBe("DENIED");
      expect(last?.get("action")).toBe("USER_UPDATED,BRAND_UPDATED");
      expect(last?.get("from")).toBe("2026-12-01");
      expect(last?.get("to")).toBe("2026-12-02");
      expect(last?.get("search")).toBe("ana");
    });

    fireEvent.click(screen.getByRole("button", { name: "Clear filters" }));
    await waitFor(() => {
      expect(window.location.search).toBe("");
    });
  });

  test("deep-linking ?entry=<uuid> loads the entry via GET /api/audit-logs/:id and closing removes it", async () => {
    server.use(
      http.get("*/api/audit-logs", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 15, total: 0, totalPages: 1, counts: { all: 0, SUCCESS: 0, DENIED: 0, FAILED: 0 } },
        }),
      ),
      http.get(`*/api/audit-logs/${ENTRY_ID}`, () => HttpResponse.json(AUDIT_RECORD)),
    );

    renderPage(`entry=${ENTRY_ID}`);

    const dialog = await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(await screen.findByText("Ana Reyes", undefined, { timeout: 3000 })).toBeInTheDocument();
    expect(dialog).toHaveTextContent(ENTRY_ID);

    fireEvent.click(screen.getByRole("button", { name: "Close" }));
    await waitFor(() => {
      expect(new URLSearchParams(window.location.search).get("entry")).toBeNull();
    });
  });
});
