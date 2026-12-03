import { useSyncExternalStore } from "react";

function createClock(intervalMs: number, syncOnVisibility = false) {
  let now = 0;
  let timer: ReturnType<typeof setInterval> | undefined;
  const listeners = new Set<() => void>();

  const tick = () => {
    now = Date.now();
    listeners.forEach((notify) => notify());
  };

  function subscribe(listener: () => void) {
    listeners.add(listener);
    if (!timer) {
      timer = setInterval(tick, intervalMs);
      if (syncOnVisibility && typeof window !== "undefined") {
        window.addEventListener("focus", tick);
        window.addEventListener("pageshow", tick);
        document.addEventListener("visibilitychange", tick);
      }
    }
    return () => {
      listeners.delete(listener);
      if (listeners.size === 0) {
        clearInterval(timer);
        timer = undefined;
        now = 0;
        if (syncOnVisibility && typeof window !== "undefined") {
          window.removeEventListener("focus", tick);
          window.removeEventListener("pageshow", tick);
          document.removeEventListener("visibilitychange", tick);
        }
      }
    };
  }

  function getSnapshot() {
    if (!now) now = Date.now();
    return now;
  }

  return () => useSyncExternalStore(subscribe, getSnapshot, () => undefined);
}

/**
 * The current time in ms, updated every second. Use only in leaf timer
 * components that display live seconds so parent pages don't re-render 60x/min.
 */
export const useNow = createClock(1_000);

/**
 * Coarse clock updated every 15 seconds (and immediately on tab focus/return),
 * suited for greeting/date headers and threshold re-bucketing without per-second
 * full-tree re-renders.
 */
export const useCoarseNow = createClock(15_000, true);
