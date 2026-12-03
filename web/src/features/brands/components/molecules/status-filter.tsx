import type { BrandStatusFilter } from "../../utils/brands";
import FilterChip from "@/src/components/ui/atoms/filter-chip";
import FilterChipGroup from "@/src/components/ui/molecules/filter-chip-group";

const FILTERS: { value: BrandStatusFilter; label: string }[] = [
  { value: "all", label: "All" },
  { value: "active", label: "Active" },
  { value: "inactive", label: "Inactive" },
];

type StatusFilterProps = {
  value: BrandStatusFilter;
  onChange: (status: BrandStatusFilter) => void;
  /** Undefined while loading or after a failed load. */
  counts?: Record<BrandStatusFilter, number>;
};

export default function StatusFilter({ value, onChange, counts }: StatusFilterProps) {
  return (
    <FilterChipGroup label="Filter by status">
      {FILTERS.map((filter) => (
        <FilterChip
          key={filter.value}
          label={filter.label}
          count={counts?.[filter.value]}
          selected={value === filter.value}
          onClick={() => onChange(filter.value)}
        />
      ))}
    </FilterChipGroup>
  );
}
