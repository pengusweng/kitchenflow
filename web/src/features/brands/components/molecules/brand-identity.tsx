import { Avatar } from "@/src/components/ui/atoms/avatar";
import BrandMark, { hasBrandLogo } from "@/src/components/ui/atoms/brand-mark";
import type { Brand } from "../../utils/brands";
import StatusBadge from "../atoms/status-badge";

// The same logo the Workspace shows (bundled for the pilot brands, else the
// uploaded one), so a brand looks the same everywhere; initials only when it
// has none. The badge sits under the code on phones so long names keep the
// full width, and moves to the right edge once there is room beside the name.
export default function BrandIdentity({ brand }: { brand: Brand }) {
  const logo = hasBrandLogo(brand.code, brand.logoUrl);
  return (
    <div className="flex flex-col gap-4">
      {logo ? (
        <div className="rounded-lg border border-hairline bg-surface-hover/60 px-4 py-2">
          <BrandMark code={brand.code} name={brand.name} logoUrl={brand.logoUrl} />
        </div>
      ) : null}
      <div className="flex items-start gap-4">
        {logo ? null : <Avatar name={brand.name} className="size-12 text-lg" />}
        <div className="flex min-w-0 flex-1 flex-col gap-0.5 pt-0.5">
          <h3 className="text-lg leading-snug font-semibold text-balance break-words text-ink">{brand.name}</h3>
          <p className="font-mono text-sm break-all text-ink-muted">{brand.code}</p>
          <div className="mt-2 sm:hidden">
            <StatusBadge status={brand.status} />
          </div>
        </div>
        <div className="hidden shrink-0 pt-1 sm:block">
          <StatusBadge status={brand.status} />
        </div>
      </div>
    </div>
  );
}
