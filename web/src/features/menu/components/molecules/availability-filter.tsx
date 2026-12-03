import FilterChip from "@/src/components/ui/atoms/filter-chip";
import FilterChipGroup from "@/src/components/ui/molecules/filter-chip-group";
import type { AvailabilityFilter as Filter } from "../../utils/menu";

const FILTERS: { value: Filter; label: string }[] = [
  { value: "all", label: "All" },
  { value: "available", label: "Available" },
  { value: "unavailable", label: "Unavailable" },
];

type AvailabilityFilterProps = {
  value: Filter;
  onChange: (availability: Filter) => void;
  /** Undefined while loading or after a failed load. */
  counts?: Record<Filter, number>;
};

export default function AvailabilityFilter({ value, onChange, counts }: AvailabilityFilterProps) {
  return (
    <FilterChipGroup label="Filter by availability">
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
