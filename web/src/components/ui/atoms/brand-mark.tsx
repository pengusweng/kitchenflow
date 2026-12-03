"use client";

import Image from "next/image";
import { useState } from "react";
import { cn } from "cn";
import aureliasLogo from "@/src/assets/brand/AureliasInasal.png";
import gamcheonLogo from "@/src/assets/brand/Gamcheon.png";
import kingKungsLogo from "@/src/assets/brand/KingKungsKafe.png";
import aureliasDarkLogo from "@/src/assets/brand/mono/aurelias-inasal.png";
import gamcheonDarkLogo from "@/src/assets/brand/mono/gamcheon.png";
import kingKungsDarkLogo from "@/src/assets/brand/mono/king-kungs-kafe.png";

// Widths are set per logo so a square mark and a 5:1 wordmark read as the same
// visual size; `small` is the same balance at row height.
const PILOT_MARKS = new Map([
  ["GC", { light: gamcheonLogo, dark: gamcheonDarkLogo, width: "w-[68px]", small: "w-10" }],
  ["AI", { light: aureliasLogo, dark: aureliasDarkLogo, width: "w-[132px]", small: "w-[84px]" }],
  ["KK", { light: kingKungsLogo, dark: kingKungsDarkLogo, width: "w-52", small: "w-[148px]" }],
]);

/** True when BrandMark has a real logo to draw (bundled for the pilot brands, or uploaded), not just the name. */
export function hasBrandLogo(code: string, logoUrl?: string | null) {
  return PILOT_MARKS.has(code.trim().toUpperCase()) || Boolean(logoUrl);
}

export default function BrandMark({ code, name, logoUrl, size = "md" }: {
  code: string;
  name: string;
  logoUrl?: string | null;
  /** "sm" fits a list row (about 40px tall, left-aligned); "md" centres it in a card. */
  size?: "md" | "sm";
}) {
  const pilot = PILOT_MARKS.get(code.trim().toUpperCase());
  const [failedSrc, setFailedSrc] = useState<string>();
  const small = size === "sm";

  if (pilot) {
    const width = small ? pilot.small : pilot.width;
    return (
      <span
        role="img"
        aria-label={name}
        className={cn("inline-flex items-center", small ? "h-10 justify-start" : "h-20 w-full justify-center")}
      >
        <Image
          alt=""
          src={pilot.light}
          unoptimized
          draggable={false}
          className={cn("h-auto max-w-full object-contain dark:hidden", width)}
        />
        <Image
          alt=""
          src={pilot.dark}
          unoptimized
          draggable={false}
          className={cn("hidden h-auto max-w-full object-contain dark:block", width)}
        />
      </span>
    );
  }

  if (logoUrl && logoUrl !== failedSrc) {
    return (
      <span
        className={cn(
          "inline-flex max-w-full items-center rounded-md dark:bg-[#f6efe6]",
          small ? "h-10 w-36 justify-start px-1.5" : "h-16 w-52 justify-center px-2.5",
        )}
      >
        {/* The API can provide logos from arbitrary brand-managed image hosts. */}
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={logoUrl}
          alt={name}
          loading="lazy"
          draggable={false}
          onError={() => setFailedSrc(logoUrl)}
          className={cn("w-full object-contain", small ? "h-8 object-left" : "h-14")}
        />
      </span>
    );
  }

  return (
    <span
      className={cn(
        "font-semibold text-ink [overflow-wrap:anywhere]",
        small ? "line-clamp-1 text-sm" : "line-clamp-2 text-center text-base",
      )}
    >
      {name}
    </span>
  );
}
