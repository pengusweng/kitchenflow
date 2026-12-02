import { expect, test } from "@playwright/test";
import { FIXTURE_API_URL, signInWith } from "./helpers";

const GC_BRAND_ID = "11111111-1111-4111-8111-111111111101";
const AI_BRAND_ID = "11111111-1111-4111-8111-111111111102";
const KK_BRAND_ID = "11111111-1111-4111-8111-111111111103";
const GC_RECIPE_ID = "66666666-6666-4666-8666-666666666601";
const CONFIDENTIAL_NOTE = "Confidential: simmer gochujang base 12 minutes at low heat.";

test.describe("Approved workspace access, restricted routes, and role/brand boundaries", () => {
  test("SUPERADMIN sees all management navigation, authoring controls, and confidential recipe notes", async ({ page }) => {
    await signInWith(page, "qa-superadmin");
    await expect(page).toHaveURL(/\/dashboard$/);

    const nav = page.getByRole("navigation", { name: "Dashboard" });
    for (const label of [
      "Workspace",
      "Orders",
      "Payments",
      "Menu & availability",
      "Kitchen overview",
      "Recipes",
      "Modifiers",
      "Audit history",
      "Brands",
      "Staff accounts",
    ]) {
      await expect(nav.getByRole("link", { name: label })).toBeVisible();
    }

    // Authorized management routes load real data.
    await nav.getByRole("link", { name: "Payments" }).click();
    await expect(page).toHaveURL(/\/dashboard\/payments$/);
    await expect(page.getByRole("table").getByRole("cell", { name: "GC-00104", exact: true })).toBeVisible();

    await nav.getByRole("link", { name: "Modifiers" }).click();
    await expect(page).toHaveURL(/\/dashboard\/modifiers$/);
    await expect(page.getByRole("table").getByText("Kimchi Side")).toBeVisible();

    await nav.getByRole("link", { name: "Audit history" }).click();
    await expect(page).toHaveURL(/\/dashboard\/audit-history$/);
    await expect(page.getByRole("heading", { name: "Audit history", level: 1 })).toBeVisible();

    await nav.getByRole("link", { name: "Brands" }).click();
    await expect(page).toHaveURL(/\/dashboard\/brands$/);
    await expect(page.getByRole("table").getByText("Gamcheon")).toBeVisible();

    await nav.getByRole("link", { name: "Staff accounts" }).click();
    await expect(page).toHaveURL(/\/dashboard\/staff$/);
    await expect(page.getByRole("table").getByRole("cell", { name: "qa-supervisor", exact: true })).toBeVisible();

    // Superadmin sees menu-item and recipe authoring controls + confidential formulation notes.
    await nav.getByRole("link", { name: "Menu & availability" }).click();
    await expect(page.getByRole("button", { name: "Add menu item" })).toBeVisible();

    await nav.getByRole("link", { name: "Recipes" }).click();
    await expect(page.getByRole("link", { name: "Add recipe" })).toBeVisible();

    await page.goto(`/dashboard/recipes/${GC_RECIPE_ID}`);
    await expect(page.getByText(CONFIDENTIAL_NOTE)).toBeVisible();
  });

  test("SUPERVISOR is blocked from admin URLs, recipe authoring, confidential notes, and forbidden APIs", async ({ page }) => {
    await signInWith(page, "qa-supervisor");
    await expect(page).toHaveURL(/\/dashboard$/);

    // Authorized routes work.
    await page.goto("/dashboard/orders");
    await expect(page.getByRole("table").getByText("GC-00104")).toBeVisible();

    await page.goto("/dashboard/payments");
    await expect(page.getByRole("table").getByRole("cell", { name: "GC-00104", exact: true })).toBeVisible();

    // Menu & Recipes are read/availability-scoped without superadmin/author write buttons.
    await page.goto("/dashboard/menu");
    await expect(page.getByRole("table").getByText("Spicy Bulgogi Rice Bowl")).toBeVisible();
    await expect(page.getByRole("button", { name: "Add menu item" })).toHaveCount(0);

    await page.goto("/dashboard/recipes");
    await expect(page.getByRole("table").getByText("Spicy Bulgogi Sauce")).toBeVisible();
    await expect(page.getByRole("link", { name: "Add recipe" })).toHaveCount(0);

    // Confidential formulation notes & recipe steps are hidden from supervisors.
    await page.goto(`/dashboard/recipes/${GC_RECIPE_ID}`);
    await expect(page.getByText("Only recipe managers and superadmins can see the steps.")).toBeVisible();
    await expect(page.getByText(CONFIDENTIAL_NOTE)).toHaveCount(0);

    // Direct forbidden management URLs render role-restricted views, never protected records.
    for (const [path, heading] of [
      ["/dashboard/staff", "Only superadmins can manage staff accounts"],
      ["/dashboard/brands", "Only superadmins can manage brands"],
      ["/dashboard/audit-history", "Only superadmins can view audit history"],
      ["/dashboard/modifiers", "Only superadmins and recipe managers can manage modifiers"],
      ["/dashboard/recipes/new", "Only recipe managers and superadmins can add recipes"],
      [`/dashboard/recipes/${GC_RECIPE_ID}/edit`, "Only recipe managers and superadmins can edit recipes"],
    ] as const) {
      await page.goto(path);
      await expect(page.getByRole("heading", { name: heading }), path).toBeVisible();
    }

    // Direct forbidden API requests via the Next.js proxy return 403, while authorized ones return 200.
    expect((await page.request.get("/api/users")).status()).toBe(403);
    expect((await page.request.get("/api/audit-logs")).status()).toBe(403);
    expect((await page.request.get("/api/modifiers")).status()).toBe(403);
    expect((await page.request.post("/api/brands", { headers: { origin: "http://localhost:3001" }, data: {} })).status()).toBe(403);
    expect((await page.request.post("/api/recipes", { headers: { origin: "http://localhost:3001" }, data: {} })).status()).toBe(403);
    expect((await page.request.get("/api/orders")).status()).toBe(200);
    expect((await page.request.get("/api/payments")).status()).toBe(200);
    expect((await page.request.get("/api/kitchen-ticket/today")).status()).toBe(200);

    const recipeRes = await page.request.get(`/api/recipes/${GC_RECIPE_ID}`);
    expect(recipeRes.status()).toBe(200);
    expect(await recipeRes.json()).not.toHaveProperty("formulation_notes");

    // Cross-origin cookie-authenticated mutation is blocked by the Next.js proxy with 403.
    const csrfRes = await page.request.post("/api/brands", {
      headers: { origin: "http://evil.test" },
      data: { name: "Rogue Brand" },
    });
    expect(csrfRes.status()).toBe(403);
    expect(await csrfRes.json()).toEqual({ message: "Invalid request origin." });
  });

  test("KITCHEN_HEAD is scoped to kitchen, menu availability, and read-only recipes", async ({ page }) => {
    await signInWith(page, "qa-kitchen");
    await expect(page).toHaveURL(/\/dashboard$/);

    const nav = page.getByRole("navigation", { name: "Dashboard" });
    for (const allowed of ["Workspace", "Menu & availability", "Kitchen overview", "Recipes"]) {
      await expect(nav.getByRole("link", { name: allowed })).toBeVisible();
    }
    for (const hidden of ["Orders", "Payments", "Modifiers", "Audit history", "Brands", "Staff accounts"]) {
      await expect(nav.getByRole("link", { name: hidden })).toHaveCount(0);
    }

    for (const [path, heading] of [
      ["/dashboard/orders", "Only supervisors and superadmins can view orders"],
      ["/dashboard/payments", "Only supervisors and superadmins can view payments"],
      ["/dashboard/modifiers", "Only superadmins and recipe managers can manage modifiers"],
      ["/dashboard/audit-history", "Only superadmins can view audit history"],
      ["/dashboard/brands", "Only superadmins can manage brands"],
      ["/dashboard/staff", "Only superadmins can manage staff accounts"],
      ["/dashboard/recipes/new", "Only recipe managers and superadmins can add recipes"],
    ] as const) {
      await page.goto(path);
      await expect(page.getByRole("heading", { name: heading }), path).toBeVisible();
    }

    expect((await page.request.get("/api/orders")).status()).toBe(403);
    expect((await page.request.get("/api/payments")).status()).toBe(403);
    expect((await page.request.get("/api/users")).status()).toBe(403);
    expect((await page.request.get("/api/audit-logs")).status()).toBe(403);
    expect((await page.request.get("/api/modifiers")).status()).toBe(403);
    expect((await page.request.get("/api/kitchen-ticket/today")).status()).toBe(200);
  });

  test("RECIPE_MANAGER is scoped to recipes, modifiers, and menu availability only", async ({ page }) => {
    await signInWith(page, "qa-recipes");
    await expect(page).toHaveURL(/\/dashboard$/);

    const nav = page.getByRole("navigation", { name: "Dashboard" });
    for (const allowed of ["Workspace", "Menu & availability", "Recipes", "Modifiers"]) {
      await expect(nav.getByRole("link", { name: allowed })).toBeVisible();
    }
    for (const hidden of ["Orders", "Payments", "Kitchen overview", "Audit history", "Brands", "Staff accounts"]) {
      await expect(nav.getByRole("link", { name: hidden })).toHaveCount(0);
    }

    // Authorized recipe & modifier surfaces work, including confidential notes.
    await nav.getByRole("link", { name: "Modifiers" }).click();
    await expect(page).toHaveURL(/\/dashboard\/modifiers$/);
    await expect(page.getByRole("table").getByText("Kimchi Side")).toBeVisible({ timeout: 10_000 });

    await page.goto(`/dashboard/recipes/${GC_RECIPE_ID}`);
    await expect(page.getByText(CONFIDENTIAL_NOTE)).toBeVisible();

    for (const [path, heading] of [
      ["/dashboard/orders", "Only supervisors and superadmins can view orders"],
      ["/dashboard/payments", "Only supervisors and superadmins can view payments"],
      ["/dashboard/kitchen-overview", "Only supervisors, kitchen heads and superadmins can view the kitchen"],
      ["/dashboard/audit-history", "Only superadmins can view audit history"],
      ["/dashboard/brands", "Only superadmins can manage brands"],
      ["/dashboard/staff", "Only superadmins can manage staff accounts"],
    ] as const) {
      await page.goto(path);
      await expect(page.getByRole("heading", { name: heading }), path).toBeVisible();
    }

    expect((await page.request.get("/api/orders")).status()).toBe(403);
    expect((await page.request.get("/api/payments")).status()).toBe(403);
    expect((await page.request.get("/api/kitchen-ticket/today")).status()).toBe(403);
    expect((await page.request.get("/api/users")).status()).toBe(403);
    expect((await page.request.get("/api/audit-logs")).status()).toBe(403);
    expect((await page.request.get("/api/recipes")).status()).toBe(200);
    expect((await page.request.get("/api/modifiers")).status()).toBe(200);
  });

  test("CASHIER_STAFF (POS-only) is blocked from Management Web and sent to /unauthorized", { tag: "@smoke" }, async ({ page }) => {
    await signInWith(page, "qa-cashier");
    await expect(page).toHaveURL(/\/unauthorized$/);
    await expect(page.getByRole("heading", { name: "Web access restricted" })).toBeVisible();
    await expect(page.getByRole("navigation", { name: "Dashboard" })).toHaveCount(0);

    for (const path of ["/dashboard", "/dashboard/orders", "/dashboard/staff", "/dashboard/payments"]) {
      await page.goto(path);
      await expect(page, `qa-cashier -> ${path}`).toHaveURL(/\/unauthorized$/);
      await expect(page.getByRole("navigation", { name: "Dashboard" })).toHaveCount(0);
    }

    for (const endpoint of ["/api/users", "/api/audit-logs", "/api/payments", "/api/kitchen-ticket/today", "/api/modifiers"]) {
      expect((await page.request.get(endpoint)).status(), `qa-cashier -> ${endpoint}`).toBe(403);
    }
    expect((await page.request.get("/api/orders")).status()).toBe(200);
  });

  test("KITCHEN_STAFF (KDS-only) is blocked from Management Web, while valid web roles leave /unauthorized", async ({ page }) => {
    await signInWith(page, "qa-kitchen-staff");
    await expect(page).toHaveURL(/\/unauthorized$/);
    await expect(page.getByRole("heading", { name: "Web access restricted" })).toBeVisible();
    await expect(page.getByRole("navigation", { name: "Dashboard" })).toHaveCount(0);

    for (const path of ["/dashboard", "/dashboard/kitchen-overview", "/dashboard/staff"]) {
      await page.goto(path);
      await expect(page, `qa-kitchen-staff -> ${path}`).toHaveURL(/\/unauthorized$/);
      await expect(page.getByRole("navigation", { name: "Dashboard" })).toHaveCount(0);
    }

    for (const endpoint of ["/api/users", "/api/audit-logs", "/api/payments", "/api/orders", "/api/modifiers"]) {
      expect((await page.request.get(endpoint)).status(), `qa-kitchen-staff -> ${endpoint}`).toBe(403);
    }
    expect((await page.request.get("/api/kitchen-ticket/today")).status()).toBe(200);

    // Valid web role visiting /unauthorized is redirected back to /dashboard.
    await signInWith(page, "qa-supervisor", undefined, "?switchAccount=1");
    await expect(page).toHaveURL(/\/dashboard$/);
    await page.goto("/unauthorized");
    await expect(page).toHaveURL(/\/dashboard$/);
  });

  test("enforces brand boundaries on Menu, Recipes, Modifiers, and brand-filtered API queries", async ({ page }) => {
    await signInWith(page, "qa-superadmin");
    await expect(page).toHaveURL(/\/dashboard$/);

    // Menu brand boundary: Gamcheon only.
    await page.goto("/dashboard/menu?brand=GC");
    const menuTable = page.getByRole("table");
    await expect(menuTable.getByText("Spicy Bulgogi Rice Bowl")).toBeVisible();
    await expect(menuTable.getByText("Paa Inasal Value Meal")).toHaveCount(0);
    await expect(menuTable.getByText("Iced Spanish Latte")).toHaveCount(0);

    // Menu brand boundary: Aurelia's Inasal only.
    await page.goto("/dashboard/menu?brand=AI");
    await expect(menuTable.getByText("Paa Inasal Value Meal")).toBeVisible();
    await expect(menuTable.getByText("Spicy Bulgogi Rice Bowl")).toHaveCount(0);
    await expect(menuTable.getByText("Iced Spanish Latte")).toHaveCount(0);

    // Recipes brand boundary: King Kungs Kafe only.
    await page.goto("/dashboard/recipes?brand=KK");
    const recipesTable = page.getByRole("table");
    await expect(recipesTable.getByText("Spanish Latte Base")).toBeVisible();
    await expect(recipesTable.getByText("Spicy Bulgogi Sauce")).toHaveCount(0);
    await expect(recipesTable.getByText("Inasal Basting Oil")).toHaveCount(0);

    // Modifiers brand boundary: selecting Gamcheon hides Aurelia's Inasal modifiers.
    await page.goto("/dashboard/modifiers");
    const modifiersTable = page.getByRole("table");
    await expect(modifiersTable.getByText("Kimchi Side")).toBeVisible({ timeout: 10_000 });
    await expect(modifiersTable.getByText("Chicken Oil")).toBeVisible();
    await page.getByRole("combobox", { name: "Filter by brand" }).selectOption("GC");
    await expect(modifiersTable.getByText("Kimchi Side")).toBeVisible();
    await expect(modifiersTable.getByText("Chicken Oil")).toHaveCount(0);

    // Direct API brand_id filters return strictly scoped brand records.
    const gcMenu = await (await page.request.get(`/api/menu-catalog?brand_id=${GC_BRAND_ID}`)).json();
    expect(gcMenu.data.length).toBeGreaterThan(0);
    expect(gcMenu.data.every((item: { brand_id: string }) => item.brand_id === GC_BRAND_ID)).toBe(true);

    const aiRecipes = await (await page.request.get(`/api/recipes?brand_id=${AI_BRAND_ID}`)).json();
    expect(aiRecipes.data.length).toBeGreaterThan(0);
    expect(aiRecipes.data.every((recipe: { brand_id: string }) => recipe.brand_id === AI_BRAND_ID)).toBe(true);

    const gcModifiers = await (await page.request.get(`/api/modifiers?brand_id=${GC_BRAND_ID}`)).json();
    expect(gcModifiers.data.map((m: { name: string }) => m.name)).toEqual(["Kimchi Side"]);

    const kkOrders = await (await page.request.get(`/api/orders?brand_id=${KK_BRAND_ID}`)).json();
    expect(kkOrders.data.length).toBeGreaterThan(0);
    expect(kkOrders.data.every((order: { order_code: string }) => order.order_code.startsWith("KK-"))).toBe(true);
  });
});

test.describe("Expired, revoked, and unauthenticated sessions plus cached-data isolation", () => {
  test("unauthenticated direct API requests return 401 without leaking protected data", async ({ request }) => {
    for (const endpoint of [
      "/api/auth/me",
      "/api/users",
      "/api/orders",
      "/api/payments",
      "/api/audit-logs",
      "/api/brands",
      "/api/modifiers",
      "/api/recipes",
      "/api/kitchen-ticket/today",
    ]) {
      const response = await request.get(endpoint);
      expect(response.status(), endpoint).toBe(401);
    }
  });

  test("rejects replayed cookie after sign-out and clears restricted cached data for the next account", async ({ page, context }) => {
    // 1. Sign in as SUPERADMIN and populate React Query caches with sensitive pages.
    await signInWith(page, "qa-superadmin");
    await expect(page).toHaveURL(/\/dashboard$/);

    await page.goto("/dashboard/orders");
    await expect(page.getByRole("table").getByText("GC-00104")).toBeVisible();

    await page.goto("/dashboard/staff");
    await expect(page.getByRole("table").getByRole("cell", { name: "qa-supervisor", exact: true })).toBeVisible();

    const revokedCookie = (await context.cookies()).find(({ name }) => name === "kkfc_session");
    expect(revokedCookie?.value).toBeTruthy();

    // 2. Sign out and verify the cookie is cleared.
    await page.getByRole("button", { name: "Account menu for King Owner" }).click();
    await page.getByRole("menuitem", { name: "Sign out" }).click();
    await expect(page).toHaveURL(/\/login$/);
    expect((await context.cookies()).some(({ name }) => name === "kkfc_session")).toBe(false);

    // 3. Replaying the revoked session cookie fails on API (401) and redirects protected pages to /login.
    await context.addCookies([{
      name: "kkfc_session",
      value: revokedCookie!.value,
      url: "http://localhost:3001",
      httpOnly: true,
      sameSite: "Lax",
    }]);
    expect((await page.request.get("/api/auth/me")).status()).toBe(401);
    expect((await page.request.get("/api/users")).status()).toBe(401);

    await page.goto("/dashboard/staff");
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.getByText("qa-supervisor")).toHaveCount(0);

    // 4. Sign in as RECIPE_MANAGER in the same browser context: previous SUPERADMIN cached data must NOT appear.
    await signInWith(page, "qa-recipes");
    await expect(page).toHaveURL(/\/dashboard$/);
    await expect(page.getByRole("region", { name: "Recipe overview" })).toBeVisible();
    await expect(page.getByText("GC-00104")).toHaveCount(0);
    await expect(page.getByText("qa-supervisor")).toHaveCount(0);

    await page.goto("/dashboard/orders");
    await expect(page.getByRole("heading", { name: "Only supervisors and superadmins can view orders" })).toBeVisible();
    await expect(page.getByText("GC-00104")).toHaveCount(0);

    await page.goto("/dashboard/staff");
    await expect(page.getByRole("heading", { name: "Only superadmins can manage staff accounts" })).toBeVisible();
    await expect(page.getByText("qa-supervisor")).toHaveCount(0);
  });

  test("handles server-side expired and revoked sessions without exposing cached restricted data on next sign-in", async ({ page, context }) => {
    // Part A: Server-side session expiry mid-session.
    await signInWith(page, "qa-superadmin");
    await expect(page).toHaveURL(/\/dashboard$/);
    await page.goto("/dashboard/payments");
    await expect(page.getByRole("table").getByRole("cell", { name: "GC-00104", exact: true })).toBeVisible();

    const firstToken = (await context.cookies()).find(({ name }) => name === "kkfc_session")?.value;
    expect(firstToken).toBeTruthy();

    const expireRes = await page.request.post(`${FIXTURE_API_URL}/__test/sessions/expire`, {
      data: { token: firstToken },
    });
    expect(await expireRes.json()).toEqual({ expired: true });

    expect((await page.request.get("/api/payments")).status()).toBe(401);
    await page.goto("/dashboard/payments");
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.getByText("GC-00104")).toHaveCount(0);

    // Part B: Sign in as KITCHEN_HEAD after expiry without explicit sign-out — cached payments must be cleared.
    await signInWith(page, "qa-kitchen");
    await expect(page).toHaveURL(/\/dashboard$/);
    await expect(page.getByRole("region", { name: "Kitchen summary" })).toBeVisible();
    await expect(page.getByText("Paid orders")).toHaveCount(0);

    await page.goto("/dashboard/payments");
    await expect(page.getByRole("heading", { name: "Only supervisors and superadmins can view payments" })).toBeVisible();
    await expect(page.getByText("GC-00104")).toHaveCount(0);

    // Part C: Server-side revocation mid-session forces redirect to /login and 401 on API.
    const secondToken = (await context.cookies()).find(({ name }) => name === "kkfc_session")?.value;
    expect(secondToken).toBeTruthy();

    const revokeRes = await page.request.post(`${FIXTURE_API_URL}/__test/sessions/revoke`, {
      data: { token: secondToken },
    });
    expect(await revokeRes.json()).toEqual({ revoked: true });

    expect((await page.request.get("/api/kitchen-ticket/today")).status()).toBe(401);
    await page.goto("/dashboard/kitchen-overview");
    await expect(page).toHaveURL(/\/login$/);
  });
});
