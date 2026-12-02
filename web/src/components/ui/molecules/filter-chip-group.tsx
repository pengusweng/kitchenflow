"use client";

import { useLayoutEffect, useRef, type ReactNode } from "react";
import { cn } from "cn";

type FilterChipGroupProps = {
  label: string;
  children: ReactNode;
  className?: string;
};

/**
 * Shared container for a row of FilterChips. Drives one GPU-composited ink
 * pill via `clip-path: inset(... round 9999px)` so switching chips slides the
 * pill smoothly across widths and wrapped rows without Framer Motion.
 */
export default function FilterChipGroup({ label, children, className }: FilterChipGroupProps) {
  const groupRef = useRef<HTMLDivElement>(null);
  const pillRef = useRef<HTMLSpanElement>(null);
  const readyRef = useRef(false);

  useLayoutEffect(() => {
    const group = groupRef.current;
    const pill = pillRef.current;
    if (!group || !pill) return;

    let rafId = 0;

    const place = () => {
      const selected = group.querySelector<HTMLElement>('[aria-pressed="true"]');
      if (!selected || group.clientWidth === 0 || group.clientHeight === 0) {
        pill.style.opacity = "0";
        return;
      }

      const top = selected.offsetTop;
      const left = selected.offsetLeft;
      const right = Math.max(0, group.clientWidth - (left + selected.offsetWidth));
      const bottom = Math.max(0, group.clientHeight - (top + selected.offsetHeight));

      pill.style.opacity = "1";
      pill.style.clipPath = `inset(${top}px ${right}px ${bottom}px ${left}px round 9999px)`;

      if (!readyRef.current) {
        readyRef.current = true;
        group.dataset.pillReady = "";
        rafId = requestAnimationFrame(() => {
          pill.dataset.ready = "";
        });
      }
    };

    place();

    const observer = new ResizeObserver(place);
    observer.observe(group);
    const selected = group.querySelector<HTMLElement>('[aria-pressed="true"]');
    if (selected) observer.observe(selected);

    return () => {
      cancelAnimationFrame(rafId);
      observer.disconnect();
    };
  });

  return (
    <div
      ref={groupRef}
      role="group"
      aria-label={label}
      className={cn("group/chips relative isolate flex flex-wrap gap-2", className)}
    >
      <span
        ref={pillRef}
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 -z-10 bg-ink opacity-0 data-ready:transition-[clip-path] data-ready:duration-300 data-ready:ease-out-expo motion-reduce:transition-none"
      />
      {children}
    </div>
  );
}
