"use client";

import { Menu } from "@base-ui/react/menu";
import { Check, ChevronDown, ChevronRight, Minus } from "lucide-react";
import { cn } from "cn";
import { ACTION_OPTIONS, actionsSummary, orderActions } from "../../utils/audit";

type ActionFilterProps = {
  /** Selected action codes; empty means every action. */
  value: string[];
  onChange: (actions: string[]) => void;
};

const POPUP =
  "max-h-(--available-height) overflow-y-auto rounded-lg bg-card p-1 text-ink shadow-[0_8px_24px_rgba(25,41,62,0.14),0_2px_8px_rgba(25,41,62,0.08)] ring-1 ring-hairline outline-none dark:shadow-none";
const ITEM =
  "flex min-h-9 cursor-pointer items-center gap-2.5 rounded-md px-2 text-sm outline-none select-none data-highlighted:bg-surface-hover pointer-coarse:min-h-11";

// A checkbox drawn inside a menu row: menu items can't hold real inputs.
function Box({ state }: { state: "on" | "off" | "some" }) {
  return (
    <span
      aria-hidden="true"
      className={cn(
        "grid size-4 shrink-0 place-items-center rounded-[4px] border",
        state === "off" ? "border-control" : "border-primary bg-primary text-primary-foreground",
      )}
    >
      {state === "on" ? <Check className="size-3" strokeWidth={3} /> : null}
      {state === "some" ? <Minus className="size-3" strokeWidth={3} /> : null}
    </span>
  );
}

// Categories first; pointing at (or tapping) one opens its actions beside it.
// Any mix of actions can be ticked, and the menu stays open while ticking.
export default function ActionFilter({ value, onChange }: ActionFilterProps) {
  const selected = new Set(value);
  const summary = actionsSummary(value);

  const set = (codes: string[], on: boolean) => {
    const next = new Set(selected);
    for (const code of codes) {
      if (on) next.add(code);
      else next.delete(code);
    }
    onChange(orderActions([...next]));
  };

  return (
    <Menu.Root>
      <Menu.Trigger
        aria-label={`Filter by action: ${summary}`}
        className="flex h-10 w-full cursor-pointer items-center gap-2 rounded-lg border border-control bg-field px-3 text-left text-base text-ink outline-none focus-visible:border-primary focus-visible:ring-2 focus-visible:ring-primary/15 data-popup-open:border-primary sm:w-60 sm:shrink-0 md:text-sm"
      >
        <span className="min-w-0 flex-1 truncate">{summary}</span>
        <ChevronDown aria-hidden="true" className="size-4 shrink-0 text-ink-muted" />
      </Menu.Trigger>
      <Menu.Portal>
        <Menu.Positioner className="z-50 outline-none" align="start" sideOffset={4}>
          <Menu.Popup className={cn(POPUP, "w-(--anchor-width) min-w-60")}>
            {ACTION_OPTIONS.map((group) => {
              const codes = group.actions.map((action) => action.code);
              const count = codes.filter((code) => selected.has(code)).length;
              const all = count === codes.length;
              return (
                <Menu.SubmenuRoot key={group.label}>
                  <Menu.SubmenuTrigger openOnHover delay={75} className={cn(ITEM, "data-popup-open:bg-surface-hover")}>
                    <span className="flex-1">{group.label}</span>
                    {count ? (
                      <span className="rounded-full bg-primary/12 px-1.5 text-xs font-semibold text-primary-ink tabular-nums">
                        {all ? "All" : count}
                      </span>
                    ) : null}
                    <ChevronRight aria-hidden="true" className="size-4 shrink-0 text-ink-muted" />
                  </Menu.SubmenuTrigger>
                  <Menu.Portal>
                    <Menu.Positioner
                      className="z-50 outline-none"
                      side="right"
                      align="start"
                      alignOffset={-4}
                      sideOffset={2}
                    >
                      <Menu.Popup className={cn(POPUP, "w-max max-w-[min(20rem,calc(100vw-2rem))] min-w-56")}>
                        <Menu.CheckboxItem
                          checked={all}
                          onCheckedChange={(on) => set(codes, on)}
                          className={cn(ITEM, "font-semibold")}
                        >
                          <Box state={all ? "on" : count ? "some" : "off"} />
                          All {group.label.toLowerCase()}
                        </Menu.CheckboxItem>
                        <Menu.Separator className="mx-1 my-1 h-px bg-hairline" />
                        {group.actions.map((action) => (
                          <Menu.CheckboxItem
                            key={action.code}
                            checked={selected.has(action.code)}
                            onCheckedChange={(on) => set([action.code], on)}
                            className={ITEM}
                          >
                            <Box state={selected.has(action.code) ? "on" : "off"} />
                            {action.label}
                          </Menu.CheckboxItem>
                        ))}
                      </Menu.Popup>
                    </Menu.Positioner>
                  </Menu.Portal>
                </Menu.SubmenuRoot>
              );
            })}
            {value.length ? (
              <>
                <Menu.Separator className="mx-1 my-1 h-px bg-hairline" />
                <Menu.Item onClick={() => onChange([])} className={cn(ITEM, "font-semibold")}>
                  Show all actions
                </Menu.Item>
              </>
            ) : null}
          </Menu.Popup>
        </Menu.Positioner>
      </Menu.Portal>
    </Menu.Root>
  );
}
