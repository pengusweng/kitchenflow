import FilterChip from "@/src/components/ui/atoms/filter-chip";
import FilterChipGroup from "@/src/components/ui/molecules/filter-chip-group";
import type { MenuBrand, MenuCounts } from "../../utils/menu";

type BrandFilterProps = {
  brands: MenuBrand[];
  /** Brand code; undefined means every brand. */
  value: string | undefined;
  onChange: (brand: string | undefined) => void;
  /** Undefined while loading or after a failed load. */
  counts?: MenuCounts["brands"];
  /** True while the brand catalog is still loading on initial mount. */
  loading?: boolean;
};

const CHIP_SKELETON_WIDTHS = ["w-28", "w-32", "w-36"];

// Brand is the page's main axis, so every brand is one tap away instead of
// behind a select. Each chip also says how many of its items are off, so a
// shortage in one brand shows even while looking at another.
export default function BrandFilter({ brands, value, onChange, counts, loading = false }: BrandFilterProps) {
  const chips = [
    { code: undefined, label: "All brands", key: "all" },
    ...brands.map((brand) => ({ code: brand.code, label: brand.name, key: brand.code })),
  ];

  return (
    <FilterChipGroup label="Filter by brand">
      {chips.map((chip) => {
        const count = counts ? (counts[chip.key] ?? { total: 0, unavailable: 0 }) : undefined;
        return (
          <FilterChip
            key={chip.key}
            label={chip.label}
            count={count?.total}
            selected={value === chip.code}
            onClick={() => onChange(chip.code)}
          />
        );
      })}
      {loading && brands.length === 0
        ? CHIP_SKELETON_WIDTHS.map((width, index) => (
            <span
              key={index}
              aria-hidden="true"
              className={`block h-9 shrink-0 rounded-full bg-ink/8 motion-safe:animate-pulse ${width}`}
            />
          ))
        : null}
    </FilterChipGroup>
  );
}
