import { Ban, Eye, Pencil } from "lucide-react";
import { TableCell, TableRow } from "@/components/ui/table";
import IconAction from "@/src/components/ui/atoms/icon-action";
import type { Brand } from "../../utils/brands";
import StatusBadge from "../atoms/status-badge";

type BrandRowProps = {
  brand: Brand;
  onView: (brand: Brand) => void;
  onEdit: (brand: Brand) => void;
  onDeactivate: (brand: Brand) => void;
};

// Keeps an inactive row's eye lined up with the active rows' eyes.
function Slot() {
  return <span aria-hidden="true" className="size-8 shrink-0 pointer-coarse:size-11" />;
}

export default function BrandRow({ brand, onView, onEdit, onDeactivate }: BrandRowProps) {
  // The API only edits and deactivates active brands, and can't reactivate.
  const active = brand.status === "active";
  return (
    <TableRow className="border-hairline hover:bg-surface-hover/50">
      <TableCell className="px-3 py-3 font-mono text-ink-muted md:px-4">{brand.code}</TableCell>
      <TableCell className="px-3 py-3 font-semibold whitespace-normal text-ink md:px-4">{brand.name}</TableCell>
      <TableCell className="px-3 py-3 md:px-4">
        <StatusBadge status={brand.status} />
      </TableCell>
      <TableCell className="py-2 pr-1.5 pl-1 md:pr-2 md:pl-4">
        <div className="flex items-center justify-end gap-0.5">
          <IconAction icon={Eye} tooltip="View" label={`View ${brand.name}`} onClick={() => onView(brand)} />
          {active ? (
            <>
              <IconAction icon={Pencil} tooltip="Edit" label={`Edit ${brand.name}`} onClick={() => onEdit(brand)} />
              <IconAction
                icon={Ban}
                tooltip="Deactivate"
                label={`Deactivate ${brand.name}`}
                onClick={() => onDeactivate(brand)}
                tone="danger"
              />
            </>
          ) : (
            <>
              <Slot />
              <Slot />
            </>
          )}
        </div>
      </TableCell>
    </TableRow>
  );
}
