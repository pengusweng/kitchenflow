"use client";

import { useEffect, useRef, useState } from "react";
import { cn } from "cn";

// The two corner waves behind every screen. Each path breathes between its
// resting shape and an alternate one while drifting a little sideways. The
// login runs them big and quicker; work pages run them slower so they stay
// ambient, and pin them to the viewport so long tables never scroll them away.

const SPLINE = "0.45 0 0.55 1;0.45 0 0.55 1";

const TOP = {
  viewBox: "0 0 217 129",
  paths: [
    ["M0 0H217C175 55 115 56 61 70C25 81 11 103 0 129Z", "M0 0H217C185 52 128 59 73 70C31 82 13 104 0 129Z"],
    ["M0 0H143C96 40 49 37 0 56Z", "M0 0H143C110 38 62 40 0 60Z"],
  ],
  drift: -14,
};

const BOTTOM = {
  viewBox: "345 393 441 212",
  paths: [
    ["M345 605C402 551 435 542 507 553C644 578 659 449 786 393V605Z", "M345 605C418 549 451 545 523 553C658 575 675 452 786 393V605Z"],
    ["M444 605C524 553 579 555 624 557C692 559 739 505 786 485V605Z", "M444 605C540 552 595 557 640 557C705 557 752 507 786 483V605Z"],
  ],
  drift: 22,
};

const FILLS = ["var(--wave-1)", "var(--wave-2)"];

type WavesProps = {
  /** Breathe and drift. Always still under prefers-reduced-motion. */
  animated?: boolean;
  /** "page": corners of the content, scrolling with it. "viewport": stays in view on long pages. */
  anchor?: "page" | "viewport";
  /** "login" is the large hero size; "work" mirrors the top wave to the right, clear of the page title. */
  variant?: "default" | "login" | "work";
};

export default function Waves({ animated = false, anchor = "page", variant = "default" }: WavesProps) {
  const rootRef = useRef<HTMLDivElement>(null);
  // SMIL only mounts on the client, so a reduced-motion visitor never sees a frame of movement.
  const [live, setLive] = useState(false);
  const period = variant === "work" ? [16, 20] : [8, 10];

  useEffect(() => {
    if (!animated) return;
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)");
    const sync = () => setLive(!reduced.matches);
    sync();
    reduced.addEventListener("change", sync);
    return () => reduced.removeEventListener("change", sync);
  }, [animated]);

  // Pause while the tab is hidden or the waves are off screen.
  useEffect(() => {
    if (!live) return;
    const layers = Array.from(rootRef.current?.querySelectorAll("svg") ?? []);
    const visible = new Set<Element>();
    const update = () =>
      layers.forEach((layer) =>
        document.hidden || !visible.has(layer) ? layer.pauseAnimations() : layer.unpauseAnimations(),
      );
    const observer = new IntersectionObserver((entries) => {
      entries.forEach((entry) => (entry.isIntersecting ? visible.add(entry.target) : visible.delete(entry.target)));
      update();
    });
    layers.forEach((layer) => observer.observe(layer));
    document.addEventListener("visibilitychange", update);
    return () => {
      observer.disconnect();
      document.removeEventListener("visibilitychange", update);
    };
  }, [live]);

  const layer = (shape: typeof TOP, index: number, className: string) => (
    <svg viewBox={shape.viewBox} className={cn("absolute h-auto max-w-full", className)}>
      {shape.paths.map(([rest, alt], pathIndex) => (
        <path key={pathIndex} d={rest} fill={FILLS[pathIndex]}>
          {live ? (
            <>
              <animate
                attributeName="d"
                values={`${rest};${alt};${rest}`}
                dur={`${period[index]}s`}
                begin={`${-pathIndex * 0.8}s`}
                repeatCount="indefinite"
                calcMode="spline"
                keyTimes="0;0.5;1"
                keySplines={SPLINE}
              />
              <animateTransform
                attributeName="transform"
                type="translate"
                values={`0 0;${shape.drift} 0;0 0`}
                dur={`${period[index]}s`}
                begin={`${-pathIndex * 1.4}s`}
                repeatCount="indefinite"
                calcMode="spline"
                keyTimes="0;0.5;1"
                keySplines={SPLINE}
              />
            </>
          ) : null}
        </path>
      ))}
    </svg>
  );

  const top = {
    default: "top-0 left-0 w-48 lg:w-80",
    login: "top-0 left-0 w-72 lg:w-112",
    // Mirrored: the drift is in the SVG's own space, so it still eases off the edge.
    work: "top-0 right-0 w-56 -scale-x-100 lg:w-96",
  }[variant];
  const bottom = {
    default: "right-0 bottom-0 w-64 lg:w-100",
    login: "right-0 bottom-0 w-96 lg:w-160",
    work: "right-0 bottom-0 w-72 lg:w-120",
  }[variant];

  return (
    // overflow-clip, not hidden: hidden would make this a scroll container and break the sticky layer.
    <div ref={rootRef} aria-hidden="true" className="pointer-events-none absolute inset-0 -z-10 overflow-clip">
      <div className={cn("relative", anchor === "viewport" ? "sticky top-0 h-dvh" : "h-full")}>
        {layer(TOP, 0, top)}
        {layer(BOTTOM, 1, bottom)}
      </div>
    </div>
  );
}
