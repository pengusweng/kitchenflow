import { useState } from "react";
import { PIN_LENGTH } from "@/src/features/pin/components/molecules/pin-input";
import { ApiError } from "@/src/lib/api-error";
import { updateMyPin } from "../services/account-security.service";

export type ResetMyPinField = "pin" | "confirm" | "password";

const MAX_PASSWORD_LENGTH = 32;

function pinUpdateError(error: unknown): { field?: ResetMyPinField; message: string } {
  if (!(error instanceof ApiError)) {
    return { message: "Unable to update your PIN. Please try again." };
  }
  if (error.code === "INVALID_CREDENTIALS") {
    return { field: "password", message: "Current password is incorrect. Try again." };
  }
  if (error.code === "ACCESS_DENIED" || error.status === 403) {
    return { message: "Only superadmin accounts can reset a PIN." };
  }
  if (error.status === 401) {
    return { message: "Your session has expired. Sign in again to continue." };
  }
  return { message: error.message };
}

/** Validates a new 4-digit PIN and current password, then calls PATCH /api/pin. */
export function useResetMyPin(onSaved: () => void) {
  const [submitting, setSubmitting] = useState(false);
  const [invalid, setInvalid] = useState<{ field: ResetMyPinField; message: string } | null>(null);
  const [serverError, setServerError] = useState<string | null>(null);

  async function submit(pin: string, confirm: string, password: string): Promise<ResetMyPinField | null> {
    setServerError(null);

    if (pin.length !== PIN_LENGTH) {
      setInvalid({ field: "pin", message: "Enter a 4-digit PIN." });
      return "pin";
    }
    if (confirm !== pin) {
      setInvalid({ field: "confirm", message: "The PINs don't match. Enter the same PIN twice." });
      return "confirm";
    }
    if (password.length === 0) {
      setInvalid({ field: "password", message: "Enter your current password to confirm." });
      return "password";
    }
    if (password.length > MAX_PASSWORD_LENGTH) {
      setInvalid({ field: "password", message: `Password can be at most ${MAX_PASSWORD_LENGTH} characters.` });
      return "password";
    }
    setInvalid(null);

    setSubmitting(true);
    try {
      await updateMyPin(pin, password);
      onSaved();
      return null;
    } catch (error) {
      const parsed = pinUpdateError(error);
      if (parsed.field) {
        setInvalid({ field: parsed.field, message: parsed.message });
        return parsed.field;
      }
      setServerError(parsed.message);
      return null;
    } finally {
      setSubmitting(false);
    }
  }

  return {
    submit,
    submitting,
    invalid,
    error: invalid?.message ?? serverError,
    clearErrors: () => {
      setInvalid(null);
      setServerError(null);
    },
  };
}
