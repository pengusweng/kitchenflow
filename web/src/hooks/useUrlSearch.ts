"use client";

import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { replaceSearchParams } from "@/src/lib/search-params";

/**
 * A list's search box, kept in the URL as ?q= so a refresh, Back from a
 * detail page, or a shared link brings the same results back. The input
 * stays local state so typing never waits on the URL.
 */
export function useUrlSearch(): [string, (next: string) => void] {
  const searchParams = useSearchParams();
  const [query, setQueryState] = useState(() => searchParams.get("q") ?? "");

  function setQuery(next: string) {
    setQueryState(next);
    replaceSearchParams(searchParams, (params) => {
      if (next.trim()) params.set("q", next);
      else params.delete("q");
    });
  }

  return [query, setQuery];
}
