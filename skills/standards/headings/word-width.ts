import { isValidElement, type ReactNode } from "react";

/*
 * How wide each character is in the heading face, in ems. These come from one
 * wide, heavy face. Replace them with your own: `words-check.mjs --measure` prints
 * the table for the h1 on a page. A character that isn't listed counts as the
 * widest one, so a guess is never too narrow.
 */
const EMS: ReadonlyArray<readonly [characters: string, ems: number]> = [
  ["'’‘|", 0.22],
  [".:!", 0.28],
  ['ilj"*+;=,', 0.33],
  ["I`()[]“”^", 0.42],
  ["-/f–_~?", 0.7],
  ["tLFzEZ", 0.63],
  ["ckrvyTKs0123456789$", 0.7],
  ["aeghnoqubdpxéPR", 0.72],
  ["BCDGHJOQSUVXY", 0.76],
  ["ANM&%#", 0.98],
  ["mwW@", 1.09],
];
const WIDEST = 1.09;
const WIDTHS = new Map(
  EMS.flatMap(([set, ems]) => [...set].map((c) => [c, ems] as const)),
);

/** The plain words inside a node. */
export function textOf(node: ReactNode): string {
  if (typeof node === "string" || typeof node === "number") return String(node);
  if (Array.isArray(node)) return node.map(textOf).join("");
  if (isValidElement<{ children?: ReactNode }>(node)) {
    return node.type === "br" ? " " : textOf(node.props.children);
  }
  return "";
}

/**
 * The widest single word in ems, rounded up. A line can turn at a space or after a
 * hyphen, so those end a word. A no-break space doesn't.
 */
export function widestWord(text: string): number {
  const words = text.split(/[ \n\t]+|(?<=-)/);
  const ems = words.map((word) =>
    [...word].reduce((sum, character) => sum + (WIDTHS.get(character) ?? WIDEST), 0),
  );
  return Math.ceil(Math.max(1, ...ems) * 100) / 100;
}
