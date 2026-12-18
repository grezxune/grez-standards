import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { afterEach, describe, expect, it, vi } from "vitest";

import { rowStagger, VIEW } from "./motion-tokens";

// The component library. Adjust the path to the app.
const UI = __dirname;
const SOURCES = readdirSync(UI)
  .filter((file) => file.endsWith(".tsx"))
  .map((file) => ({ file, text: readFileSync(join(UI, file), "utf8") }));

/** Pretends the window is `width` pixels wide. */
function windowOf(width: number) {
  vi.stubGlobal("window", {
    matchMedia: (query: string) => ({
      matches: width >= Number(/min-width: (\d+)px/.exec(query)?.[1] ?? Infinity),
    }),
  });
}

describe("VIEW", () => {
  it("reveals by distance into the window, never by a share of the element", () => {
    // A share fails on phones: 25% of a stacked list is a whole screen of nothing.
    expect(VIEW.amount).toBe("some");
    expect(VIEW.margin).toMatch(/^0px 0px -\d+% 0px$/);
  });
});

describe("reveals in the components", () => {
  it("triggers every reveal with VIEW", () => {
    const inline = SOURCES.filter(({ text }) =>
      [...text.matchAll(/viewport=\{([^}]*)\}?/g)].some((m) => m[1] !== "VIEW"),
    ).map(({ file }) => file);
    expect(inline).toEqual([]);
  });

  it("opens every curtain with EASE_OUT", () => {
    // EASE_IN_OUT barely moves for its first third, so a curtain over a big
    // area leaves the phone's screen blank for half a second.
    const slow = SOURCES.filter(
      ({ text }) => text.includes('"inset(100%') && text.includes("EASE_IN_OUT"),
    ).map(({ file }) => file);
    expect(slow).toEqual([]);
  });
});

describe("rowStagger", () => {
  afterEach(() => vi.unstubAllGlobals());

  it("never delays during server rendering", () => {
    expect(rowStagger(3, 0.1, { lg: 4 })).toBe(0);
  });

  it("never delays items stacked on a phone", () => {
    windowOf(412);
    expect([0, 1, 2, 3].map((i) => rowStagger(i, 0.1, { sm: 2, lg: 4 }))).toEqual([
      0, 0, 0, 0,
    ]);
  });

  it("restarts the delay on each row", () => {
    windowOf(700);
    expect([0, 1, 2, 3].map((i) => rowStagger(i, 0.1, { sm: 2, lg: 4 }))).toEqual([
      0, 0.1, 0, 0.1,
    ]);
  });

  it("delays each item in turn when they share one row", () => {
    windowOf(1024);
    expect([0, 1, 2, 3, 4].map((i) => rowStagger(i, 0.12, { lg: 5 }))).toEqual([
      0, 0.12, 0.24, 0.36, 0.48,
    ]);
  });
});
