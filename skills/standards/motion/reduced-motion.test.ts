import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { type ReactElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";

let reduce = false;
vi.mock("motion/react", async (importOriginal) => ({
  ...(await importOriginal<typeof import("motion/react")>()),
  useReducedMotion: () => reduce,
}));

// The component library. Adjust the path to the app.
const UI = __dirname;

/**
 * Every component in the library that reads the reduced-motion setting, keyed
 * by file name and drawn the way a page draws it. The server renders before it
 * knows the setting, and React keeps the server's styles when it hydrates, so
 * the first frame must not change with it. Add each reader, for example:
 *
 *   "photo.tsx": () => createElement(Photo, { src: IMAGE, alt: "A test photo" }),
 */
const READERS: Record<string, () => ReactElement> = {};

function draw(render: () => ReactElement, reduced: boolean) {
  reduce = reduced;
  return renderToStaticMarkup(render());
}

describe("reduced motion", () => {
  for (const [file, render] of Object.entries(READERS)) {
    it(`${file} draws the same first frame either way`, () => {
      expect(draw(render, true)).toBe(draw(render, false));
    });
  }

  it("checks every component that reads the setting", () => {
    const readers = readdirSync(UI)
      .filter((file) => file.endsWith(".tsx") && !file.includes(".test."))
      .filter((file) =>
        readFileSync(join(UI, file), "utf8").includes("useReducedMotion("),
      );
    expect(readers.sort()).toEqual(Object.keys(READERS).sort());
  });
});
