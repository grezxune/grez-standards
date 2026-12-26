import type { CSSProperties, ReactNode } from "react";

import { textOf, widestWord } from "./word-width";

/*
 * Each size is the theme's size, or the largest that fits the longest word on one
 * line of the heading's own column, whichever is smaller. `cqi` measures that
 * column. Name the sizes after the theme's type tokens.
 */
const SIZES = {
  page: "text-[length:min(var(--text-page),calc(100cqi/var(--word)))] leading-[var(--text-page--line-height)]",
  section:
    "text-[length:min(var(--text-section),calc(100cqi/var(--word)))] leading-[var(--text-section--line-height)]",
  item: "text-[length:min(var(--text-item),calc(100cqi/var(--word)))] leading-[var(--text-item--line-height)]",
} as const;

/**
 * Text in the heading face that never splits a word. It shrinks to fit a narrow
 * column instead. Its box fills the row it sits in, so give it a row of its own.
 */
export function FitText({
  as: Tag = "p",
  size = "section",
  id,
  children,
}: {
  as?: "h1" | "h2" | "h3" | "p" | "blockquote";
  size?: keyof typeof SIZES;
  id?: string;
  children: ReactNode;
}) {
  return (
    <div className="@container w-full min-w-0">
      <Tag
        id={id}
        className={`font-display wrap-normal ${SIZES[size]}`}
        style={{ "--word": widestWord(textOf(children)) } as CSSProperties}
      >
        {children}
      </Tag>
    </div>
  );
}

/** A heading. `level` is its place in the outline, and `size` is how it looks. */
export function Heading({
  level,
  size = "section",
  id,
  children,
}: {
  level: 1 | 2 | 3;
  size?: keyof typeof SIZES;
  id?: string;
  children: ReactNode;
}) {
  return (
    <FitText as={`h${level}`} size={size} id={id}>
      {children}
    </FitText>
  );
}
