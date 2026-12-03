"use client";

import { useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore } from "react";
import { usePathname } from "next/navigation";
import { Menu, X } from "lucide-react";
import { cn } from "cn";
import { Button } from "@/components/ui/button";
import { useAccountSecurity } from "@/src/features/account-security/containers/account-security-provider";
import { useLogout } from "@/src/features/auth/hooks/useLogout";
import { RailTransition, WordmarkTransition } from "@/src/components/layout/shared-transitions";
import { Logo } from "@/src/components/ui/atoms/logo";
import NavUser, { NavUserProps } from "../molecules/nav-user";
import { railFade } from "../../utils/railFade";
import { navGroupsFor } from "../../utils/navItems";
import NavSection from "../molecules/nav-section";
import NavHighlight from "../molecules/nav-highlight";
import NavThemeToggle from "../molecules/nav-theme-toggle";

const DESKTOP_QUERY = "(min-width: 64rem)";

function subscribeDesktop(onChange: () => void) {
  const query = window.matchMedia(DESKTOP_QUERY);
  query.addEventListener("change", onChange);
  return () => query.removeEventListener("change", onChange);
}

export default function Navbar({
  user,
}: {
  user: Pick<NavUserProps, "name" | "role" | "username"> & { id?: string };
}) {
  const pathname = usePathname();
  const groups = navGroupsFor(user.role);
  const [open, setOpen] = useState(false);
  const [collapsed, setCollapsed] = useState(false);
  const close = () => setOpen(false);
  const logout = useLogout();
  const { openResetPin, openResetPassword } = useAccountSecurity();
  const isSuperadmin = user.role === "SUPERADMIN";

  const [pending, setPending] = useState<{ href: string; from: string } | null>(null);
  // Once the route has changed (the click landed, or back/forward moved us), the
  // click is no longer pending. Left set, it would win again whenever we return to
  // `from` — e.g. the dashboard restored on the next sign-in, or the back button.
  if (pending && pending.from !== pathname) setPending(null);
  const activeHref = pending && pending.from === pathname ? pending.href : pathname;
  const navigate = (href: string) => {
    close();
    setPending({ href, from: pathname });
  };


  const navRef = useRef<HTMLElement>(null);
  const highlightRef = useRef<HTMLDivElement>(null);
  const placedRef = useRef(false);
  useLayoutEffect(() => {
    const highlight = highlightRef.current;
    const link = navRef.current?.querySelector<HTMLElement>(`[data-nav-href="${activeHref}"]`);
    if (!highlight) return;
    if (!link) {
      highlight.style.visibility = "hidden";
      return;
    }
    const top = link.offsetTop;
    const bottom = top + link.offsetHeight;
    const box = (right: string) =>
      `inset(${top}px ${right} calc(100% - ${bottom}px) 0.75rem round 0.375rem)`;
    highlight.style.visibility = "";

    if (placedRef.current) {
      // Already on screen: the clip's transition slides the pill across.
      highlight.style.clipPath = box("0.75rem");
      return;
    }

    placedRef.current = true;
    highlight.style.clipPath = box("calc(100% - 0.75rem)");
    let outerRaf = 0;
    let innerRaf = 0;
    const clearEntering = () => delete highlight.dataset.entering;
    outerRaf = requestAnimationFrame(() => {
      innerRaf = requestAnimationFrame(() => {
        highlight.dataset.ready = "";
        highlight.dataset.entering = "";
        highlight.style.clipPath = box("0.75rem");
        // From here on, moves use the shorter slide timing.
        highlight.addEventListener("transitionend", clearEntering, { once: true });
      });
    });

    return () => {
      cancelAnimationFrame(outerRaf);
      cancelAnimationFrame(innerRaf);
      highlight.removeEventListener("transitionend", clearEntering);
    };
  }, [activeHref]);

  // Close the mobile menu and drop any pending click when the page is hidden
  // (e.g. on sign-out), so neither comes back when the dashboard is restored.
  useLayoutEffect(
    () => () => {
      setOpen(false);
      setPending(null);
    },
    [],
  );

  // Mobile: the burger opens the dropdown menu. Desktop: it collapses the sidebar to icons.
  const toggle = () => {
    if (window.matchMedia(DESKTOP_QUERY).matches) setCollapsed((value) => !value);
    else setOpen((value) => !value);
  };

  // The same button does two jobs, so its name and state follow whichever one it has now.
  const isDesktop = useSyncExternalStore(
    subscribeDesktop,
    () => window.matchMedia(DESKTOP_QUERY).matches,
    () => true,
  );
  const toggleLabel = isDesktop
    ? collapsed
      ? "Expand sidebar"
      : "Collapse sidebar"
    : open
      ? "Close menu"
      : "Open menu";

  // Escape closes the phone menu and hands focus back to the button that opened it.
  const toggleRef = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (!open) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key !== "Escape") return;
      setOpen(false);
      toggleRef.current?.focus();
    };
    document.addEventListener("keydown", onKey);
    return () => document.removeEventListener("keydown", onKey);
  }, [open]);

  return (
    <RailTransition>
    <aside
      className={cn(
        "sticky top-0 z-40 flex shrink-0 flex-col overflow-hidden bg-rail text-white transition-[width] duration-300 ease-drawer motion-reduce:transition-none lg:h-dvh",
        collapsed ? "lg:w-16" : "lg:w-60",
      )}
    >
      {/* The burger sits 14px in from the rail's right edge, which also centres it
          in the 64px collapsed rail, so it rides the edge instead of jumping. */}
      <div className="relative flex h-16 shrink-0 items-center justify-end px-3.5">
        <WordmarkTransition>
          <span className={cn("absolute top-1/2 left-4 inline-block -translate-y-1/2", railFade(collapsed))}>
            <Logo height={28} eager className="h-7" />
          </span>
        </WordmarkTransition>
        <Button
          variant="ghost"
          size="icon-lg"
          ref={toggleRef}
          aria-label={toggleLabel}
          aria-controls="dashboard-nav"
          aria-expanded={isDesktop ? !collapsed : open}
          onClick={toggle}
          // The shared ghost style fills an expanded button; on the navy rail it stays a quiet icon.
          className="text-white hover:bg-white/10 hover:text-white aria-expanded:bg-transparent aria-expanded:text-white aria-expanded:hover:bg-white/10 pointer-coarse:size-11"
        >
          {/* Menu and X cross-rotate on mobile; desktop always shows the menu icon. */}
          <span className="relative size-5">
            <Menu
              className={cn(
                "absolute inset-0 size-5 transition-[scale,rotate,opacity] duration-300 ease-drawer motion-reduce:transition-opacity motion-reduce:duration-150",
                open && "max-lg:scale-50 max-lg:rotate-90 max-lg:opacity-0",
              )}
            />
            <X
              className={cn(
                "absolute inset-0 size-5 transition-[scale,rotate,opacity] duration-300 ease-drawer motion-reduce:transition-opacity motion-reduce:duration-150 lg:hidden",
                !open && "scale-50 -rotate-90 opacity-0",
              )}
            />
          </span>
        </Button>
      </div>

      {/* Mobile: the panel slides open by animating its grid row from 0fr to 1fr.
          `invisible` (applied once the close finishes) keeps it out of the tab order. */}
      <div
        className={cn(
          "grid transition-[grid-template-rows,opacity,visibility] duration-300 ease-drawer motion-reduce:transition-none lg:visible lg:flex lg:min-h-0 lg:flex-1 lg:flex-col lg:opacity-100",
          open ? "visible grid-rows-[1fr] opacity-100" : "invisible grid-rows-[0fr] opacity-0",
        )}
      >
        <div className="flex max-h-[calc(100dvh-4rem)] min-h-0 flex-col overflow-hidden border-t border-rail-line lg:max-h-none lg:flex-1 lg:border-t-0">
        <nav
          id="dashboard-nav"
          aria-label="Dashboard"
          ref={navRef}
          className="relative min-h-0 flex-1 overflow-x-hidden overflow-y-auto px-3 pb-4"
        >
          {groups.map((group) => (
            <NavSection
              key={group.label ?? "main"}
              {...group}
              activeHref={activeHref}
              collapsed={collapsed}
              onNavigate={navigate}
            />
          ))}
          <NavHighlight ref={highlightRef} groups={groups} collapsed={collapsed} />
        </nav>
        <div className="border-t border-rail-line">
          <NavThemeToggle collapsed={collapsed} />
          <NavUser
            name={user.name}
            role={user.role}
            username={user.username}
            collapsed={collapsed}
            signingOut={logout.isPending}
            onSignOut={() => logout.mutate()}
            onResetPin={
              isSuperadmin
                ? () => {
                    close();
                    openResetPin(user.id);
                  }
                : undefined
            }
            onResetPassword={
              isSuperadmin && user.id
                ? () => {
                    const id = user.id;
                    if (!id) return;
                    close();
                    openResetPassword(id);
                  }
                : undefined
            }
          />
        </div>
        </div>
      </div>
    </aside>
    </RailTransition>
  );
}
