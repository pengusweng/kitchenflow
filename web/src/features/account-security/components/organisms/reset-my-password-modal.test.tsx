// @vitest-environment jsdom
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { http, HttpResponse } from "msw";
import { expect, test, vi } from "vitest";
import { server } from "@/tests/mocks/server";
import PinProvider from "@/src/features/pin/containers/pin-provider";
import ResetMyPasswordModal from "./reset-my-password-modal";

const USER_ID = "00000000-0000-4000-8000-000000000001";

const UPDATED_USER = {
  user_id: USER_ID,
  username: "superadmin",
  first_name: "King",
  last_name: "Admin",
  role: "SUPERADMIN",
  is_active: true,
  created_at: "2026-10-01T00:00:00.000Z",
  modified_at: "2026-12-03T12:00:00.000Z",
};

function renderModal(onSwitchToPin = vi.fn()) {
  const onOpenChange = vi.fn();
  const user = userEvent.setup();
  render(
    <PinProvider>
      <ResetMyPasswordModal
        userId={USER_ID}
        open
        onOpenChange={onOpenChange}
        onSwitchToPin={onSwitchToPin}
      />
    </PinProvider>,
  );
  return { user, onOpenChange, onSwitchToPin };
}

test("blocks submission when password is too short or does not match", async () => {
  let attempts = 0;
  server.use(
    http.patch(`*/api/users/${USER_ID}`, () => {
      attempts += 1;
      return HttpResponse.json(UPDATED_USER);
    }),
  );

  const { user } = renderModal();

  await user.type(await screen.findByLabelText("New password"), "short");
  await user.type(screen.getByLabelText("Confirm new password"), "short");
  await user.click(screen.getByRole("button", { name: "Continue with PIN" }));
  expect(await screen.findByRole("alert")).toHaveTextContent("Password must be at least 8 characters.");

  await user.clear(screen.getByLabelText("New password"));
  await user.type(screen.getByLabelText("New password"), "NewPass123!");
  await user.clear(screen.getByLabelText("Confirm new password"));
  await user.type(screen.getByLabelText("Confirm new password"), "Different123!");
  await user.click(screen.getByRole("button", { name: "Continue with PIN" }));
  expect(await screen.findByRole("alert")).toHaveTextContent("The passwords don't match.");
  expect(attempts).toBe(0);
});

test("confirms with 4-digit PIN, retries invalid PIN, and updates via PATCH /api/users/:id", async () => {
  const sent: { body?: unknown; actionPin?: string | null } = {};
  server.use(
    http.patch(`*/api/users/${USER_ID}`, async ({ request }) => {
      const pin = request.headers.get("x-action-pin");
      if (pin !== "1234") {
        return HttpResponse.json({ code: "INVALID_PIN", message: "Invalid PIN." }, { status: 403 });
      }
      sent.body = await request.json();
      sent.actionPin = pin;
      return HttpResponse.json(UPDATED_USER);
    }),
  );

  const { user, onOpenChange } = renderModal();

  await user.type(await screen.findByLabelText("New password"), "NewPass123!");
  await user.type(screen.getByLabelText("Confirm new password"), "NewPass123!");
  await user.click(screen.getByRole("button", { name: "Continue with PIN" }));

  expect(await screen.findByRole("heading", { name: "Confirm with your PIN" })).toBeInTheDocument();

  // Wrong PIN keeps the PIN dialog open and allows retry.
  await user.type(screen.getByLabelText("4-digit PIN"), "9999");
  expect(await screen.findByText("Incorrect PIN. Try again.")).toBeInTheDocument();

  // Correct PIN saves the new password and shows the confirmation state.
  await user.type(screen.getByLabelText("4-digit PIN"), "1234");
  expect(await screen.findByText("Your password has been updated.")).toBeInTheDocument();
  expect(sent).toEqual({
    body: { password: "NewPass123!" },
    actionPin: "1234",
  });

  await user.click(screen.getByRole("button", { name: "Done" }));
  expect(onOpenChange).toHaveBeenCalledWith(false);
});

test("offers switching to PIN reset when the user forgot their PIN", async () => {
  const { user, onSwitchToPin } = renderModal();
  await user.click(await screen.findByRole("button", { name: "Forgot your PIN? Reset it with your password" }));
  expect(onSwitchToPin).toHaveBeenCalledTimes(1);
});
