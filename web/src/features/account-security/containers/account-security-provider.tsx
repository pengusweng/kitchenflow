"use client";

import dynamic from "next/dynamic";
import { createContext, useContext, useState, type ReactNode } from "react";

const ResetMyPinModal = dynamic(() => import("../components/organisms/reset-my-pin-modal"), { ssr: false });
const ResetMyPasswordModal = dynamic(() => import("../components/organisms/reset-my-password-modal"), { ssr: false });

type ActiveModal = "pin" | "password" | null;

type AccountSecurityContextValue = {
  openResetPin: (userId?: string) => void;
  openResetPassword: (userId: string) => void;
};

const AccountSecurityContext = createContext<AccountSecurityContextValue>({
  openResetPin: () => {},
  openResetPassword: () => {},
});

export function useAccountSecurity() {
  return useContext(AccountSecurityContext);
}

/**
 * Mounted once in the dashboard layout so both the sidebar account menu and
 * the Workspace security card share a single pair of lazy-loaded dialogs.
 */
export default function AccountSecurityProvider({ children }: { children: ReactNode }) {
  const [active, setActive] = useState<ActiveModal>(null);
  const [userId, setUserId] = useState<string | null>(null);
  const [pinMounted, setPinMounted] = useState(false);
  const [passwordMounted, setPasswordMounted] = useState(false);

  function openResetPin(id?: string) {
    if (id) setUserId(id);
    setPinMounted(true);
    setActive("pin");
  }

  function openResetPassword(id: string) {
    setUserId(id);
    setPasswordMounted(true);
    setActive("password");
  }

  return (
    <AccountSecurityContext.Provider value={{ openResetPin, openResetPassword }}>
      {children}
      {pinMounted ? (
        <ResetMyPinModal
          open={active === "pin"}
          onOpenChange={(open) => {
            if (!open && active === "pin") setActive(null);
          }}
          onSwitchToPassword={userId ? () => openResetPassword(userId) : undefined}
        />
      ) : null}
      {passwordMounted && userId ? (
        <ResetMyPasswordModal
          userId={userId}
          open={active === "password"}
          onOpenChange={(open) => {
            if (!open && active === "password") setActive(null);
          }}
          onSwitchToPin={() => openResetPin(userId)}
        />
      ) : null}
    </AccountSecurityContext.Provider>
  );
}
