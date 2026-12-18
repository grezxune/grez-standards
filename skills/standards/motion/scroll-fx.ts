import type { CSSProperties } from "react";

/** The values a scroll effect in globals.css reads. */
export type ScrollFxValues = Partial<
  Record<"from" | "to" | "rest" | "start" | "end" | "pan", string>
>;

/**
 * The style that hands values to a scroll effect (`fx-drift`, `fx-slide`, and
 * the rest in globals.css) as `--fx-*` custom properties.
 */
export function scrollFx(values: ScrollFxValues): CSSProperties {
  const style: Record<string, string> = {};
  for (const [key, value] of Object.entries(values)) {
    if (value !== undefined) style[`--fx-${key}`] = value;
  }
  return style as CSSProperties;
}
