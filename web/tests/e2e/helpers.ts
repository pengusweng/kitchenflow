import type { Page } from "@playwright/test";

export const FIXTURE_USERNAME = "qa-supervisor";
export const FIXTURE_PASSWORD = "qa-password";
export const FIXTURE_API_URL = `http://127.0.0.1:${process.env.PLAYWRIGHT_FIXTURE_PORT ?? "3101"}`;

export async function signIn(page: Page, password = FIXTURE_PASSWORD) {
  await signInWith(page, FIXTURE_USERNAME, password);
}

export async function signInWith(page: Page, username: string, password = FIXTURE_PASSWORD, query = "") {
  await page.goto(`/login${query}`);
  await page.getByLabel("Username").fill(username);
  await page.getByLabel("Password", { exact: true }).fill(password);
  await page.getByRole("button", { name: "Sign in", exact: true }).click();
}
