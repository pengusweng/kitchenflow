/**
 * Replaces URL query parameters in-place without triggering a Next.js navigation cycle,
 * keeping browser history and bookmarkable filter links synchronized.
 *
 * It starts from the live address, not the `current` snapshot a component rendered
 * with, so two updates in one handler (say, clearing the search box and then the
 * other filters) never undo each other. `current` is the fallback outside a browser.
 */
export function replaceSearchParams(current: URLSearchParams, mutate: (params: URLSearchParams) => void) {
  const next = new URLSearchParams(typeof window === "undefined" ? current.toString() : window.location.search);
  mutate(next);
  const qs = next.toString();
  window.history.replaceState(null, "", qs ? `?${qs}` : window.location.pathname);
}
