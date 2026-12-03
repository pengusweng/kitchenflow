"use client";

import { environmentManager, QueryClient, QueryClientProvider } from "@tanstack/react-query";
import type { ReactNode } from "react";
import PinProvider from "@/src/features/pin/containers/pin-provider";

let browserQueryClient: QueryClient | undefined;

function makeQueryClient() {
  return new QueryClient({
    defaultOptions: {
      queries: {
        // Keep reference data warm across quick dashboard navigations; live views override explicitly.
        staleTime: 30_000,
      },
    },
  });
}

function getQueryClient() {
  if (environmentManager.isServer()) return makeQueryClient();

  browserQueryClient ??= makeQueryClient();
  return browserQueryClient;
}

export default function Providers({ children }: { children: ReactNode }) {
  const queryClient = getQueryClient();

  return (
    <QueryClientProvider client={queryClient}>
      <PinProvider>{children}</PinProvider>
    </QueryClientProvider>
  );
}
