import FilterChip from "@/src/components/ui/atoms/filter-chip";
import FilterChipGroup from "@/src/components/ui/molecules/filter-chip-group";
import { STATUS_LABEL, type OrderStatus, type OrderStatusFilter } from "../../utils/orders";

// Lifecycle order, so the chips read left to right the way an order moves.
const STATUSES: OrderStatus[] = ["DRAFT", "CONFIRMED", "PREPARING", "COMPLETED", "CANCELLED", "VOIDED"];

const FILTERS: { value: OrderStatusFilter; label: string }[] = [
  { value: "all", label: "All" },
  ...STATUSES.map((status) => ({ value: status, label: STATUS_LABEL[status] })),
];

type StatusFilterProps = {
  value: OrderStatusFilter;
  onChange: (status: OrderStatusFilter) => void;
  /** Undefined while loading or after a failed load. */
  counts?: Record<OrderStatusFilter, number>;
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
