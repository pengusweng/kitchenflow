import { cn } from "cn";

// Sized to one 20px line of table text by default so skeleton rows match real row heights.
// Uses cn() so taller or rounded shapes override cleanly without pill-stretching.
export default function SkeletonBar({ className }: { className?: string }) {
  return <span className={cn("my-0.75 block h-3.5 rounded-md skeleton-shimmer", className)} />;
}
