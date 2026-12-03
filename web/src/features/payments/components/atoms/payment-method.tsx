import { Banknote, CreditCard, Smartphone, Truck } from "lucide-react";
import { KIND_LABEL, type PaymentKind } from "../../utils/payments";

// Same treatment as the orders Payment cell: ordinary ink, with the kind
// carried by a muted leading icon so the column scans without turning loud.
const ICON: Record<PaymentKind, typeof Banknote> = {
  CASH: Banknote,
  CARD: CreditCard,
  E_WALLET: Smartphone,
  GRABFOOD: Truck,
  FOODPANDA: Truck,
};

export default function PaymentMethod({ kind }: { kind: PaymentKind }) {
  const Icon = ICON[kind];
  return (
    <span className="flex w-fit items-center gap-1.5 whitespace-nowrap text-ink">
      <Icon aria-hidden="true" className="size-4 shrink-0 text-ink-muted" strokeWidth={2} />
      <span className="self-baseline">{KIND_LABEL[kind]}</span>
    </span>
  );
}
