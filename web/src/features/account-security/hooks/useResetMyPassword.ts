import { useState } from "react";
import { usePin } from "@/src/features/pin/hooks/usePin";
import { ApiError } from "@/src/lib/api-error";
import { updateMyPassword } from "../services/account-security.service";

export type ResetMyPasswordField = "password" | "confirm";

const MIN_PASSWORD_LENGTH = 8;
const MAX_PASSWORD_LENGTH = 32;

function passwordUpdateError(error: unknown): string {
  if (!(error instanceof ApiError)) {
    return "Unable to update your password. Please try again.";
  }
  if (error.code === "ACCESS_DENIED" || error.status === 403) {
    return "Only superadmin accounts can reset this password.";
  }
  if (error.status === 401) {
    return "Your session has expired. Sign in again to continue.";
  }
  return error.message;
}

/** Validates a new password, then prompts for the superadmin's 4-digit PIN before saving. */
export function useResetMyPassword(userId: string, onSaved: () => void) {
  const { withPin } = usePin();
  const [submitting, setSubmitting] = useState(false);
  const [invalid, setInvalid] = useState<{ field: ResetMyPasswordField; message: string } | null>(null);
  const [serverError, setServerError] = useState<string | null>(null);

  async function submit(password: string, confirm: string): Promise<ResetMyPasswordField | null> {
    setServerError(null);

    if (password.length < MIN_PASSWORD_LENGTH) {
      setInvalid({ field: "password", message: `Password must be at least ${MIN_PASSWORD_LENGTH} characters.` });
      return "password";
    }
    if (password.length > MAX_PASSWORD_LENGTH) {
      setInvalid({ field: "password", message: `Password can be at most ${MAX_PASSWORD_LENGTH} characters.` });
      return "password";
    }
    if (confirm !== password) {
      setInvalid({ field: "confirm", message: "The passwords don't match. Enter the same password twice." });
      return "confirm";
    }
    setInvalid(null);

    setSubmitting(true);
    try {
      const done = await withPin((actionPin) => updateMyPassword(userId, password, actionPin), {
        title: "Confirm with your PIN",
        description: "Enter your 4-digit PIN to save your new password.",
      });
      if (done) onSaved(); // undefined means the PIN prompt was cancelled: keep the form open.
    } catch (error) {
      setServerError(passwordUpdateError(error));
    } finally {
      setSubmitting(false);
    }
    return null;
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
