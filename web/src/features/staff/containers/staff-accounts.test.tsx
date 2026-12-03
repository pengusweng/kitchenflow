// @vitest-environment jsdom
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { useSyncExternalStore } from "react";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { PinContext } from "@/src/features/pin/hooks/usePin";
import { server } from "@/tests/mocks/server";
import StaffAccounts from "./staff-accounts";

const USER_ID = "22222222-2222-4222-8222-222222222222";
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

const USER_RECORD = {
  user_id: USER_ID,
  username: "maria.santos",
  first_name: "Maria",
  last_name: "Santos",
  role: "SUPERVISOR" as const,
  is_active: true,
  created_at: "2026-12-01T08:00:00.000Z",
  modified_at: "2026-12-01T08:00:00.000Z",
};

const USERS_PAGE = {
  data: [USER_RECORD],
  meta: {
    page: 1,
    limit: 15,
    total: 1,
    totalPages: 1,
    counts: { all: 1, active: 1, inactive: 0 },
  },
};

function renderPage(initialQuery = "") {
  window.history.replaceState(null, "", initialQuery ? `/dashboard/staff?${initialQuery}` : "/dashboard/staff");
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <PinContext.Provider value={{ withPin: async (fn) => fn("123456"), isPrompting: false }}>
        <StaffAccounts />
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
  window.history.replaceState(null, "", "/dashboard/staff");
});

afterEach(() => {
  window.history.replaceState = originalReplaceState;
  window.history.replaceState(null, "", "/");
  cachedSearch = "";
  cachedParams = new URLSearchParams();
});

describe("StaffAccounts URL query state", () => {
  test("reads ?status, ?role, ?sort, and ?q from the URL and sends them to GET /api/users", async () => {
    const received: URLSearchParams[] = [];
    server.use(
      http.get("*/api/users", ({ request }) => {
        received.push(new URL(request.url).searchParams);
        return HttpResponse.json(USERS_PAGE);
      }),
    );

    renderPage("status=active&role=SUPERVISOR&sort=name:asc&q=maria");

    expect(await screen.findByText("Maria Santos")).toBeInTheDocument();
    await waitFor(() => {
      const last = received[received.length - 1];
      expect(last?.get("status")).toBe("active");
      expect(last?.get("role")).toBe("SUPERVISOR");
      expect(last?.get("sortBy")).toBe("name");
      expect(last?.get("sortOrder")).toBe("asc");
      expect(last?.get("search")).toBe("maria");
    });
  });

  test("deep-linking ?staff=<uuid> loads the account and closing removes it from the URL", async () => {
    server.use(
      http.get("*/api/users", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 15, total: 0, totalPages: 1, counts: { all: 0, active: 0, inactive: 0 } },
        }),
      ),
      http.get(`*/api/users/${USER_ID}`, () => HttpResponse.json(USER_RECORD)),
    );

    renderPage(`staff=${USER_ID}`);

    const dialog = await screen.findByRole("dialog", undefined, { timeout: 3000 });
    expect(await screen.findByText("Maria Santos", undefined, { timeout: 3000 })).toBeInTheDocument();
    expect(dialog).toHaveTextContent(USER_ID);

    fireEvent.click(screen.getByRole("button", { name: "Close" }));
    await waitFor(() => {
      expect(new URLSearchParams(window.location.search).get("staff")).toBeNull();
    });
  });

  test("shows an error alert when ?staff= is not found", async () => {
    server.use(
      http.get("*/api/users", () =>
        HttpResponse.json({
          data: [],
          meta: { page: 1, limit: 15, total: 0, totalPages: 1, counts: { all: 0, active: 0, inactive: 0 } },
        }),
      ),
      http.get(`*/api/users/${MISSING_ID}`, () => HttpResponse.json({ message: "User not found." }, { status: 404 })),
    );

    renderPage(`staff=${MISSING_ID}`);
    expect(await screen.findByRole("alert", undefined, { timeout: 3000 })).toHaveTextContent("User not found.");
  });
});
