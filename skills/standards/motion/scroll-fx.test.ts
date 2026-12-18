import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { describe, expect, it } from "vitest";

import { scrollFx } from "./scroll-fx";

// The component library and its theme CSS. Adjust both paths to the app.
const UI = __dirname;
const CSS = readFileSync(join(UI, "../../app/globals.css"), "utf8");
const SOURCES = readdirSync(UI)
  .filter((file) => file.endsWith(".tsx"))
  .map((file) => ({ file, text: readFileSync(join(UI, file), "utf8") }));

describe("scrollFx", () => {
  it("names each value as an --fx-* custom property", () => {
    expect(scrollFx({ from: "-40px", to: "40px" })).toEqual({
      "--fx-from": "-40px",
      "--fx-to": "40px",
    });
  });

  it("leaves out values that are not set", () => {
    expect(scrollFx({ rest: undefined, pan: "0px" })).toEqual({ "--fx-pan": "0px" });
    expect(scrollFx({})).toEqual({});
  });
});

describe("scroll scenes", () => {
  const used = new Set(
    SOURCES.flatMap(({ text }) => [
      ...text.matchAll(/\b(fx-[a-z]+|scroll-scene(?:-[a-z]+)?)\b(?![-\w(])/g),
    ]).map((match) => match[1]!),
  );

  it("defines every scene and effect a component uses, with a keyframe for each effect", () => {
    const missing = [...used].flatMap((name) => [
      ...(CSS.includes(`.${name} {`) ? [] : [`.${name}`]),
      ...(name.startsWith("fx-") && !CSS.includes(`@keyframes ${name} {`)
        ? [`@keyframes ${name}`]
        : []),
    ]);
    expect(missing).toEqual([]);
  });
});
