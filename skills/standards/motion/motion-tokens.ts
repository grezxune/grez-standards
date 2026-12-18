import { type Transition, useReducedMotion } from "motion/react";

/**
 * The library's eases. Match them to the easing tokens in the theme CSS.
 * Anything that hides a large area until it reveals, such as a photo curtain,
 * opens with EASE_OUT, so it shows within a tenth of a second. EASE_IN_OUT
 * barely moves for its first third, which leaves a blank screen on a phone, so
 * it is for lines and small marks only.
 */
export const EASE_OUT = [0.16, 1, 0.3, 1] as const;
export const EASE_IN_OUT = [0.76, 0, 0.24, 1] as const;

/**
 * When an element reveals: once its top edge is a tenth of the window into
 * view, whatever its height. A share of the element fails on phones, where a
 * stacked list is several screens tall. 25% of it is a whole screen of
 * nothing, and past four screens tall it never reveals at all.
 */
export const VIEW = { once: true, amount: "some", margin: "0px 0px -10% 0px" } as const;

/** Tailwind's breakpoints, in pixels. Match them to the theme's. */
const WIDTHS = { sm: 640, md: 768, lg: 1024, xl: 1280 } as const;

/**
 * Seconds the item at `index` waits so the items in one row enter one after
 * another. `columns` maps a breakpoint to the items per row from that width
 * up. Below every breakpoint the items stack, each one enters on its own,
 * and none waits. Call it when the reveal starts, from a variant function:
 *
 *   shown: () => ({ opacity: 1, transition: { delay: rowStagger(index, 0.1, { sm: 2, lg: 4 }) } })
 */
export function rowStagger(
  index: number,
  step: number,
  columns: Partial<Record<keyof typeof WIDTHS, number>>,
): number {
  if (typeof window === "undefined") return 0;
  let perRow = 1;
  for (const [width, count] of Object.entries(columns)) {
    const px = WIDTHS[width as keyof typeof WIDTHS];
    if (window.matchMedia(`(min-width: ${px}px)`).matches) perRow = Math.max(perRow, count);
  }
  return (index % perRow) * step;
}

/**
 * Wraps transitions for effects that move with a `transform` string. motion
 * hands `transform` to the browser, which runs it on the compositor, while
 * `x`, `y`, and `scale` run on the main thread and stutter on a busy phone.
 * motion's reduced-motion setting only skips those separate keys, so under
 * reduced motion this jumps `transform` straight to its end. Fades still play.
 */
export function useMove(): (transition: Transition) => Transition {
  const still = useReducedMotion() ?? false;
  return (transition) => (still ? { ...transition, transform: { duration: 0 } } : transition);
}
