# Web app test coverage expansion

Reviewed and extended after merging `development` into `feature/web-test-expansion` (2026-12-02). Scope of code edits is the Next.js Management Web test suite under `web/`, with cross-surface verification against the NestJS API tests (`server/`) and Flutter Staff POS router/workspace implementation (`mobile/`).

## What was updated and added

| Layer | New / updated coverage | Files |
| --- | --- | --- |
| Unit (WU) | Aligned `navItems.test.ts` with post-merge role-gated `Payments` and `SUPERADMIN`-only `Audit history`; updated `orders.test.ts` for brand-agnostic order summaries/details and added `toOrderPayment` discount mapping coverage | `web/src/features/dashboard/utils/navItems.test.ts`, `web/src/features/orders/utils/orders.test.ts` |
| Integration (WI) | Aligned `login-card.test.tsx` with updated empty-password validation copy (`"Enter your password."`); existing login/logout route and Next.js proxy CSRF/bearer-rewriting suites verified green | `web/src/features/auth/components/login-card.test.tsx`, `web/src/app/api/auth/login/route.integration.test.ts`, `web/src/app/api/auth/logout/route.integration.test.ts`, `web/src/proxy.integration.test.ts` |
| Browser E2E/smoke (WE) | Extended `auth-api.mjs` with per-session isolated tokens, real logout revocation, test-only server-side session expiry/revocation hooks, POS/KDS-only roles (`CASHIER_STAFF`, `KITCHEN_STAFF`), role-gated `/api/users`, `/api/audit-logs`, `/api/payments`, `/api/modifiers`, `/api/brands`, `/api/recipes`, and confidential `formulation_notes` redaction. Added `access-boundaries.spec.ts` covering authorized navigation across all 4 web roles, direct forbidden URL & API requests, cross-origin CSRF rejection, brand boundaries on Menu/Recipes/Modifiers/API, expired & revoked sessions, and cached-data isolation across account transitions | `web/tests/fixtures/auth-api.mjs`, `web/tests/e2e/helpers.ts`, `web/tests/e2e/login.spec.ts`, `web/tests/e2e/session.spec.ts`, `web/tests/e2e/access-boundaries.spec.ts` |

## Verification results (2026-12-02)

| Command / Check | Result | Evidence artifact |
| --- | --- | --- |
| `npm run test` (`web/`) | **35 files, 245 tests passed** (0 failed) | `web/reports/vitest/index.html`, `web/reports/vitest.xml` |
| `npm run lint` (`web/`) | Clean (0 errors, 0 warnings) | — |
| `npm run typecheck` (`web/`) | Clean (0 errors) | — |
| `API_URL=http://127.0.0.1:3101 npm run build` (`web/`) | Passed (22/22 routes built) | — |
| Playwright Chromium E2E (`web/`) | **28 passed (51.5s), 0 failed, 0 flaky, 0 skipped** across `access-boundaries.spec.ts` (10), `login.spec.ts` (4), `session.spec.ts` (8), `workspace.spec.ts` (6) | `web/playwright-report/index.html`, `web/reports/playwright.xml` |
| `npm run test -- --testPathPatterns="auth"` (`server/`) | **5 suites, 134 tests passed** (`auth.service.spec.ts`, `auth.http.spec.ts`, `auth-audit.http.spec.ts`, `recipe-authoring.service.spec.ts`, `recipe-authoring.http.spec.ts`) | — |

## Acceptance criteria evidence summary

1. **Authorized navigation, direct forbidden URL/API requests, role and brand boundaries**
   - Verified in `web/tests/e2e/access-boundaries.spec.ts`, `web/tests/e2e/login.spec.ts`, `web/tests/e2e/workspace.spec.ts`, and `web/src/features/dashboard/utils/navItems.test.ts`:
     - `SUPERADMIN` accesses all 10 nav links, authoring controls (`Add menu item`, `Add recipe`), and confidential recipe `formulation_notes`.
     - `SUPERVISOR` accesses Workspace, Orders, Payments, Menu & availability (no `Add menu item`), Kitchen overview, and read-only Recipes (no `Add recipe`, no `formulation_notes`, no recipe steps); direct visits to `/dashboard/staff`, `/dashboard/brands`, `/dashboard/audit-history`, `/dashboard/modifiers`, `/dashboard/recipes/new`, and `/dashboard/recipes/[id]/edit` render access-restricted views; direct `/api/users`, `/api/audit-logs`, `/api/modifiers`, `POST /api/brands`, `POST /api/recipes`, and cross-origin mutations return `403`.
     - `KITCHEN_HEAD` is scoped to Workspace, Menu & availability, Kitchen overview, and read-only Recipes; direct forbidden URLs render access-restricted views and `/api/orders`, `/api/payments`, `/api/users`, `/api/audit-logs`, `/api/modifiers` return `403`.
     - `RECIPE_MANAGER` is scoped to Workspace, Menu & availability, Recipes (with `formulation_notes`), and Modifiers; direct visits to Orders, Payments, Kitchen overview, Audit history, Brands, and Staff render access-restricted views and forbidden API endpoints return `403`.
     - `CASHIER_STAFF` and `KITCHEN_STAFF` are redirected to `/unauthorized` (`403 Web access restricted`) on sign-in and on any direct `/dashboard/*` URL, with zero dashboard nav rendered and `403` on forbidden management APIs.
     - Brand boundaries verified on `/dashboard/menu?brand=GC|AI`, `/dashboard/recipes?brand=KK`, `/dashboard/modifiers` brand selector, and direct `/api/menu-catalog?brand_id=...`, `/api/recipes?brand_id=...`, `/api/modifiers?brand_id=...`, `/api/orders?brand_id=...`.

2. **Expired or revoked sessions and restricted cached data isolation**
   - Verified in `web/tests/e2e/access-boundaries.spec.ts` and `web/tests/e2e/session.spec.ts`:
     - Unauthenticated direct requests to `/api/auth/me`, `/api/users`, `/api/orders`, `/api/payments`, `/api/audit-logs`, `/api/brands`, `/api/modifiers`, `/api/recipes`, and `/api/kitchen-ticket/today` return `401`.
     - Signed-out visitors to all 12 server-guarded routes redirect to `/login`.
     - Replaying a logged-out `kkfc_session` cookie returns `401` on `/api/auth/me` and `/api/users` and redirects `/dashboard/staff` to `/login`.
     - Server-side expired and revoked sessions return `401` on protected APIs and redirect protected pages to `/login`.
     - Both `useLogout` (`web/src/features/auth/hooks/useLogout.ts`) and `LoginPage` (`web/src/features/auth/containers/login.tsx`) invoke `queryClient.removeQueries()`; Playwright confirms that `SUPERADMIN` cached orders/payments/staff records (`GC-00104`, `qa-supervisor`) are never displayed after signing out or after session expiry when `RECIPE_MANAGER` or `KITCHEN_HEAD` signs in next.

3. **Staff POS and Management Web remain task-focused**
   - **Management Web (`web/`)**: Role-tailored back-office workspace (`WorkspacePage` / `navItems.ts`) with no counter POS cart/checkout register or KDS ticket-advancing actions; POS/KDS-only staff roles (`CASHIER_STAFF`, `KITCHEN_STAFF`) are cleanly routed to `/unauthorized`.
   - **Staff POS (`mobile/`)**: Verified by `mobile/lib/app/router.dart`, `mobile/lib/core/models/user_role.dart`, and `mobile/lib/shared/widgets/workspace_switcher.dart` (covered by `mobile/test/router_test.dart`, `mobile/test/protected_routes_test.dart`, and `mobile/test/shared/widgets/workspace_switcher_test.dart`):
     - Routes are strictly operational (`/menu`, `/orders`, `/orders/checkout`, `/orders/cancel`, `/kitchen-tickets`, `/availability`) — no back-office staff account, brand, modifier, recipe authoring, or audit management routes exist in the mobile POS app.
     - `CASHIER_STAFF` is scoped to POS (`/menu`, `/orders`, `/orders/checkout`) and redirected away from `/kitchen-tickets` and `/orders/cancel`.
     - `KITCHEN_STAFF` and `KITCHEN_HEAD` are scoped to KDS (`/kitchen-tickets`, `/availability`) and redirected away from POS and cancel routes.
     - Only `SUPERADMIN` and `SUPERVISOR` see `WorkspaceSwitcher` to toggle between POS and KDS.
     - On session expiry (`sessionTokenProvider.expire`), token and role are cleared and `routerProvider` redirects immediately to `/login`.

4. **Playwright HTML report verification**
   - `web/playwright-report/index.html` is present (573,782 bytes, freshly generated on 2026-12-02) alongside `web/reports/playwright.xml`.
   - Decoded embedded `report.json` inside `web/playwright-report/index.html` confirms:
     - `total: 28`, `expected: 28`, `unexpected: 0`, `flaky: 0`, `skipped: 0`, `ok: true`
     - All 4 Web Management E2E spec files present and green: `access-boundaries.spec.ts` (10/10), `login.spec.ts` (4/4), `session.spec.ts` (8/8), `workspace.spec.ts` (6/6).

## Running locally

From `web/`:

```powershell
$env:API_URL = 'http://127.0.0.1:3101'
npm.cmd run test
npm.cmd run lint
npm.cmd run typecheck
npm.cmd run build
npm.cmd run test:e2e
npm.cmd run test:e2e:report
```
