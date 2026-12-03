import { updateUser } from "@/src/features/staff/services/users.service";
import { ApiError } from "@/src/lib/api-error";

/**
 * Updates the signed-in superadmin's own 4-digit PIN via PATCH /api/pin.
 * Confirmed with their current account password rather than X-Action-Pin,
 * and clears any active PIN lockout on success.
 */
export async function updateMyPin(pin: string, password: string): Promise<true> {
  let response: Response;
  try {
    response = await fetch("/api/pin", {
      method: "PATCH",
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({ pin, password }),
      cache: "no-store",
      signal: AbortSignal.timeout(10_000),
    });
  } catch {
    throw ApiError.network();
  }

  if (!response.ok) {
    throw await ApiError.fromResponse(response, "Unable to update your PIN. Please try again.");
  }

  return true;
}

/**
 * Updates the signed-in superadmin's own password via PATCH /api/users/:id.
 * Protected by PinGuard (X-Action-Pin) and revokes all other active sessions
 * while keeping the current session signed in.
 */
export async function updateMyPassword(userId: string, password: string, actionPin: string): Promise<true> {
  await updateUser(userId, { password }, actionPin);
  return true;
}
