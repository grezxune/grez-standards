"use client";

import { useEffect, useId, useRef, type KeyboardEvent, type ReactNode } from "react";
import { AnimatePresence, motion, useIsPresent } from "motion/react";
import { X } from "lucide-react";
import { IconButton } from "./button";
import { cn } from "./cn";
import { spring } from "./motion";

/** The CSS variable AppShell reads to keep its last row clear of a fixed banner. */
const CLEARANCE = "--floating-banner-clearance";

/**
 * Sets the page's bottom clearance to the card's height while the card shows, so the banner never
 * covers the end of the page. Cleared when the card leaves.
 */
function useClearance(active: boolean) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const card = ref.current;
    if (!active || !card) return;
    const root = document.documentElement;
    const measure = () => root.style.setProperty(CLEARANCE, `${Math.ceil(card.getBoundingClientRect().height)}px`);
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(card);
    return () => {
      observer.disconnect();
      root.style.removeProperty(CLEARANCE);
    };
  }, [active]);
  return ref;
}

/** The card itself. While it animates out it is inert, so a second tap on a button it is leaving with does nothing. */
function BannerCard({ titleId, onKeyDown, children }: { titleId: string; onKeyDown: (event: KeyboardEvent<HTMLElement>) => void; children: ReactNode }) {
  const present = useIsPresent();
  return (
    <motion.section
      aria-labelledby={titleId}
      onKeyDown={onKeyDown}
      inert={!present}
      initial={{ y: 48, opacity: 0, rotate: -1.5 }}
      animate={{ y: 0, opacity: 1, rotate: 0 }}
      exit={{ y: 32, opacity: 0 }}
      transition={spring.gentle}
      className="pointer-events-auto flex w-full max-w-(--column-narrow) flex-col gap-4 rounded-lg border-3 border-edge bg-card p-4 text-ink shadow-piece-lg"
    >
      {children}
    </motion.section>
  );
}

/**
 * A card pinned to the bottom of the screen that offers one thing, such as installing the app.
 * It is not a dialog: it takes no focus and the page stays usable around it. While it shows, the
 * page grows a bottom clearance of the card's height, and StickyBar and FloatingButton rise above
 * it, so nothing hides under it. Escape inside the card closes it, like the close button. inline
 * sits in the page instead, for previews.
 */
export function FloatingBanner({
  open = true,
  title,
  description,
  media,
  actions,
  onClose,
  closeLabel = "Close",
  placement = "fixed",
  children,
}: {
  /** Animates the card in and out. Keep the banner mounted and flip this. */
  open?: boolean;
  title: ReactNode;
  description?: ReactNode;
  /** A square picture before the title, such as the app's mark. Decorative. */
  media?: ReactNode;
  /** Buttons along the bottom edge, the main one last. */
  actions: ReactNode;
  onClose: () => void;
  closeLabel?: string;
  placement?: "fixed" | "inline";
  /** More content under the description, such as steps. */
  children?: ReactNode;
}) {
  const titleId = useId();
  const fixed = placement === "fixed";
  const cardRef = useClearance(fixed && open);

  const onKeyDown = (event: KeyboardEvent<HTMLElement>) => {
    if (event.key !== "Escape") return;
    event.stopPropagation();
    onClose();
  };

  const card = (
    <BannerCard
      key="card"
      titleId={titleId}
      onKeyDown={onKeyDown}
    >
      <div className="flex items-start gap-3">
        {media ? (
          <span aria-hidden className="shrink-0">
            {media}
          </span>
        ) : null}
        <div className="flex min-w-0 flex-1 flex-col gap-1">
          <h2 id={titleId} className="font-display text-heading-sm font-extrabold wdth-108 leading-tight text-balance">
            {title}
          </h2>
          {description ? <p className="text-pretty text-body-sm text-ink-soft">{description}</p> : null}
        </div>
        <IconButton label={closeLabel} icon={<X aria-hidden />} variant="ghost" size="sm" onClick={onClose} />
      </div>
      {children ? <div className="min-w-0">{children}</div> : null}
      <div className="flex flex-wrap items-center justify-end gap-2">{actions}</div>
    </BannerCard>
  );

  if (!fixed) return <AnimatePresence initial={false}>{open ? card : null}</AnimatePresence>;

  return (
    <div
      ref={cardRef}
      className={cn(
        // The wrapper lets taps through to the page beside the card; only the card takes them.
        "pointer-events-none fixed inset-x-0 bottom-0 z-40 flex justify-center",
        "pb-[max(1rem,env(safe-area-inset-bottom))] pl-[max(1rem,env(safe-area-inset-left))] pr-[max(1rem,env(safe-area-inset-right))]",
      )}
    >
      <AnimatePresence>{open ? card : null}</AnimatePresence>
    </div>
  );
}
