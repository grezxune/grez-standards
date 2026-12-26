import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { createElement } from "react";
import { describe, expect, it } from "vitest";

import { textOf, widestWord } from "./word-width";

// The component library. Adjust the path to the app.
const parts = readdirSync(__dirname)
  .filter((file) => file.endsWith(".tsx"))
  .map((file) => ({ file, source: readFileSync(join(__dirname, file), "utf8") }));

describe("widestWord", () => {
  // Two long words from the app's headings, as `words-check.mjs --measure` reports
  // them. Replace both with your own.
  it.each([
    ["Diagnostics", 6.774],
    ["Transmission", 7.866],
  ])("leaves room for %s", (word, measured) => {
    expect(widestWord(word)).toBeGreaterThan(measured);
    expect(widestWord(word)).toBeLessThan(measured * 1.08);
  });

  it("measures the longest word, not the whole line", () => {
    expect(widestWord("Is it safe to drive a transmission?")).toBe(
      widestWord("transmission?"),
    );
    expect(widestWord("pick-up")).toBe(widestWord("pick-"));
  });

  it("keeps words joined by a no-break space together", () => {
    expect(widestWord("A\u00a0&\u00a0B")).toBeGreaterThan(widestWord("A & B"));
  });

  it("reads the words inside elements", () => {
    expect(textOf(["Auto ", createElement("span", null, "repair"), 1982])).toBe(
      "Auto repair1982",
    );
  });
});

describe("headings in the library", () => {
  // List any part whose heading holds only a control, such as a disclosure.
  it.each(parts.filter(({ file }) => !["heading.tsx"].includes(file)))(
    "$file draws its headings with Heading",
    ({ source }) => {
      expect(source).not.toMatch(/<h[1-6][\s>]/);
    },
  );

  it.each(parts)("$file never tells a word to split", ({ source }) => {
    expect(source).not.toMatch(/break-all|break-words|wrap-anywhere|wrap-break-word/);
  });
});
