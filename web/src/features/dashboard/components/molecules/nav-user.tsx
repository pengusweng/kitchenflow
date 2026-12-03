import { useLayoutEffect, useRef, useState } from "react";
import { ChevronsUpDown, KeyRound, LockKeyhole, LogOut } from "lucide-react";
import { cn } from "cn";
import { Avatar } from "@/src/components/ui/atoms/avatar";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuGroup,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { formatRole } from "../../utils/formatRole";
import { railFade } from "../../utils/railFade";

export type NavUserProps = {
  name: string;
  role: string;
  username: string;
  collapsed: boolean;
  signingOut: boolean;
  onSignOut: () => void;
  /** Provided for SUPERADMIN only. */
  onResetPin?: () => void;
  /** Provided for SUPERADMIN only. */
  onResetPassword?: () => void;
};

type MenuAction = "signout" | "pin" | "password";

export default function NavUser({
  name,
  role,
  username,
  collapsed,
  signingOut,
  onSignOut,
  onResetPin,
  onResetPassword,
}: NavUserProps) {
  const [menuOpen, setMenuOpen] = useState(false);
  // Waits until the dropdown finishes closing before acting: prevents a fading
  // menu from reappearing after sign-out or pulling focus back from a dialog.
  const pendingAction = useRef<MenuAction | null>(null);
  const hasSecurityActions = Boolean(onResetPin || onResetPassword);

  // The account menu is transient: close it when the page is hidden.
  useLayoutEffect(
    () => () => {
      setMenuOpen(false);
      pendingAction.current = null;
    },
    [],
  );

  return (
    <div className="p-2">
      <DropdownMenu
        open={menuOpen}
        onOpenChange={setMenuOpen}
        onOpenChangeComplete={(open) => {
          if (open || !pendingAction.current) return;
          const action = pendingAction.current;
          pendingAction.current = null;
          if (action === "signout") onSignOut();
          else if (action === "pin") onResetPin?.();
          else if (action === "password") onResetPassword?.();
        }}
      >
        <DropdownMenuTrigger
          aria-label={`Account menu for ${name}`}
          disabled={signingOut}
          aria-busy={signingOut}
          title={collapsed ? `${name} · ${formatRole(role)}` : undefined}
          className={cn(
            // px-2 puts the avatar's centre on the collapsed rail's centre line.
            "flex w-full cursor-pointer items-center gap-3 rounded-md px-2 py-2 text-left whitespace-nowrap transition-colors outline-none hover:bg-white/10 disabled:cursor-progress disabled:opacity-70 focus-visible:ring-2 focus-visible:ring-white/60 data-popup-open:bg-white/10",
          )}
        >
          <Avatar name={name} />
          <span className={cn("min-w-0 flex-1 leading-tight", railFade(collapsed))}>
            <span className="block truncate text-sm font-semibold">{name}</span>
            <span className="block truncate text-xs text-rail-muted">
              {signingOut ? "Signing out…" : formatRole(role)}
            </span>
          </span>
          <ChevronsUpDown aria-hidden="true" className={cn("size-4 shrink-0 text-rail-muted", railFade(collapsed))} />
        </DropdownMenuTrigger>

        {/* Collapsed rail: open beside the avatar instead of over the rail's edge. */}
        <DropdownMenuContent
          side={collapsed ? "right" : "top"}
          align={collapsed ? "end" : "start"}
          sideOffset={8}
          finalFocus={() => pendingAction.current === null}
          className={cn("min-w-56 rounded-xl p-1.5", collapsed && "w-56")}
        >
          <DropdownMenuGroup>
            <DropdownMenuLabel className="px-2 pt-1.5 pb-2">
              <span className="block text-xs text-ink-muted">Signed in as</span>
              <span className="block truncate text-sm font-medium text-ink">{username}</span>
            </DropdownMenuLabel>
          </DropdownMenuGroup>

          {hasSecurityActions ? (
            <>
              <DropdownMenuSeparator className="-mx-1.5 my-1" />
              <DropdownMenuGroup>
                {onResetPin ? (
                  <DropdownMenuItem
                    className="h-9 cursor-pointer gap-2.5 rounded-lg px-2 text-ink focus:bg-surface-hover focus:text-ink [&_svg]:text-ink-muted"
                    onClick={() => {
                      pendingAction.current = "pin";
                    }}
                  >
                    <KeyRound />
                    Reset my PIN
                  </DropdownMenuItem>
                ) : null}
                {onResetPassword ? (
                  <DropdownMenuItem
                    className="h-9 cursor-pointer gap-2.5 rounded-lg px-2 text-ink focus:bg-surface-hover focus:text-ink [&_svg]:text-ink-muted"
                    onClick={() => {
                      pendingAction.current = "password";
                    }}
                  >
                    <LockKeyhole />
                    Reset my password
                  </DropdownMenuItem>
                ) : null}
              </DropdownMenuGroup>
            </>
          ) : null}

          <DropdownMenuSeparator className="-mx-1.5 my-1" />
          <DropdownMenuItem
            className="h-9 cursor-pointer gap-2.5 rounded-lg px-2 text-ink focus:bg-surface-hover focus:text-ink [&_svg]:text-ink-muted"
            onClick={() => {
              pendingAction.current = "signout";
            }}
          >
            <LogOut />
            Sign out
          </DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>
    </div>
  );
}
