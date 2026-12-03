import { Ban } from "lucide-react";
import { CHANNEL_LABEL, type MenuItemChannel } from "../../utils/menu";

// Only the exceptions speak: an item sold everywhere says so quietly, and an
// item switched off somewhere names those channels in words, with an icon so
// it never relies on color. The detail dialog lists every channel.
export default function ChannelTags({ channels }: { channels: MenuItemChannel[] }) {
  const off = channels.filter((channel) => !channel.available);
  if (off.length === 0) return <span className="text-ink-muted">All channels</span>;
  if (off.length === channels.length)
    return <span className="font-semibold text-danger-ink">Off on every channel</span>;

  return (
    <span className="inline-flex items-baseline gap-1 text-danger-ink">
      <Ban aria-hidden="true" className="size-3.5 shrink-0 self-center" strokeWidth={2.5} />
      <span>
        <span className="font-semibold">Off</span> on {off.map((channel) => CHANNEL_LABEL[channel.channel]).join(", ")}
      </span>
    </span>
  );
}
