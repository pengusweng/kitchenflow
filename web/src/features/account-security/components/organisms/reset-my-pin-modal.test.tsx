// @vitest-environment jsdom
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { http, HttpResponse } from "msw";
import { expect, test, vi } from "vitest";
import { server } from "@/tests/mocks/server";
import ResetMyPinModal from "./reset-my-pin-modal";

function renderModal(onSwitchToPassword = vi.fn()) {
  const onOpenChange = vi.fn();
  const user = userEvent.setup();
  render(<ResetMyPinModal open onOpenChange={onOpenChange} onSwitchToPassword={onSwitchToPassword} />);
  return { user, onOpenChange, onSwitchToPassword };
}

test("blocks submission until PINs match and current password is entered", async () => {
  let called = false;
  server.use(
    http.patch("*/api/pin", () => {
      called = true;
      return HttpResponse.json({});
    }),
  );

  const { user } = renderModal();

  await user.type(await screen.findByLabelText("New 4-digit PIN"), "0456");
  await user.type(screen.getByLabelText("Confirm new 4-digit PIN"), "0465");
  await user.click(screen.getByRole("button", { name: "Save new PIN" }));
  expect(await screen.findByRole("alert")).toHaveTextContent("The PINs don't match.");

  await user.clear(screen.getByLabelText("Confirm new 4-digit PIN"));
  await user.type(screen.getByLabelText("Confirm new 4-digit PIN"), "0456");
  await user.click(screen.getByRole("button", { name: "Save new PIN" }));
  expect(await screen.findByRole("alert")).toHaveTextContent("Enter your current password to confirm.");
  expect(called).toBe(false);
});

test("saves the new PIN via PATCH /api/pin with current password and without X-Action-Pin", async () => {
  const sent: { body?: unknown; actionPin?: string | null } = {};
  server.use(
    http.patch("*/api/pin", async ({ request }) => {
      sent.body = await request.json();
      sent.actionPin = request.headers.get("x-action-pin");
      return HttpResponse.json({
        user_id: "00000000-0000-4000-8000-000000000001",
        failed_attempts: 0,
        locked_until: null,
      });
    }),
  );

  const { user, onOpenChange } = renderModal();

  await user.type(await screen.findByLabelText("New 4-digit PIN"), "0456");
  await user.type(screen.getByLabelText("Confirm new 4-digit PIN"), "0456");
  await user.type(screen.getByLabelText("Current password"), "Password123!");
  await user.click(screen.getByRole("button", { name: "Save new PIN" }));

  expect(await screen.findByText("Your PIN has been updated.")).toBeInTheDocument();
  expect(sent).toEqual({
    body: { pin: "0456", password: "Password123!" },
    actionPin: null,
  });

  await user.click(screen.getByRole("button", { name: "Done" }));
  expect(onOpenChange).toHaveBeenCalledWith(false);
});

test("shows inline password error on 401 INVALID_CREDENTIALS instead of session expiry", async () => {
  server.use(
    http.patch("*/api/pin", () =>
      HttpResponse.json({ code: "INVALID_CREDENTIALS", message: "Invalid password." }, { status: 401 }),
    ),
  );

  const { user } = renderModal();

  await user.type(await screen.findByLabelText("New 4-digit PIN"), "0456");
  await user.type(screen.getByLabelText("Confirm new 4-digit PIN"), "0456");
  await user.type(screen.getByLabelText("Current password"), "wrong-pass");
  await user.click(screen.getByRole("button", { name: "Save new PIN" }));

  expect(await screen.findByRole("alert")).toHaveTextContent("Current password is incorrect. Try again.");
  expect(screen.getByLabelText("New 4-digit PIN")).toHaveValue("0456");
});

test("offers switching to password reset when the user needs that instead", async () => {
  const { user, onSwitchToPassword } = renderModal();
  await user.click(await screen.findByRole("button", { name: "Need to reset your password instead?" }));
  expect(onSwitchToPassword).toHaveBeenCalledTimes(1);
});
