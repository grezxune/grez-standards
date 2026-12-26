#!/usr/bin/env node
// Words check: opens each page at 12 widths and fails on a word that is split
// across two lines, or a heading that runs past its box.
//
// Usage, against a production build (`next start`):
//   bun add -d playwright-core && bunx playwright-core install chromium
//   bun words-check.mjs <base URL>                    every page in the sitemap
//   bun words-check.mjs <base URL> <path> [path...]   those pages
//   bun words-check.mjs --measure <base URL> [path]   letter widths of that page's h1
//
// `--measure` prints each character's width in ems, for the table in
// word-width.ts, and the width of each word in the h1, for its test. Set
// CHROME_PATH to use a browser that is already installed.
import { chromium } from "playwright-core";

const args = process.argv.slice(2);
const measure = args[0] === "--measure";
const [base, ...only] = measure ? args.slice(1) : args;
if (!base) {
  console.error("usage: words-check.mjs [--measure] <base URL> [path...]");
  process.exit(2);
}
const WIDTHS = [320, 360, 390, 430, 600, 768, 900, 1024, 1180, 1280, 1440, 1920];

const browser = await chromium.launch(
  process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {},
);

async function sitePaths() {
  const response = await fetch(`${base}/sitemap.xml`);
  if (!response.ok) throw new Error("No sitemap.xml, so name the pages to check.");
  const xml = await response.text();
  return [...xml.matchAll(/<loc>(.*?)<\/loc>/g)].map(
    (match) => new URL(match[1]).pathname,
  );
}

/** Runs in the page. Every word that is drawn on two lines or leaves its box. */
function findBadWords() {
  const bad = new Set();
  const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  for (let node = walker.nextNode(); node; node = walker.nextNode()) {
    const parent = node.parentElement;
    if (!parent || parent.closest("script,style,noscript,svg,.sr-only")) continue;
    if (!parent.checkVisibility()) continue;
    const box = parent.closest("h1,h2,h3,p,li,a,button,blockquote,dd,dt,div");
    const range = document.createRange();
    for (const match of node.data.matchAll(/[^\s-]+-?/g)) {
      range.setStart(node, match.index);
      range.setEnd(node, match.index + match[0].length);
      const rects = [...range.getClientRects()].filter((rect) => rect.width > 0);
      const first = rects[0];
      if (!first) continue;
      if (rects.some((rect) => Math.abs(rect.top - first.top) > first.height / 2)) {
        bad.add(`split "${match[0]}" in <${parent.tagName.toLowerCase()}>`);
      }
      const edge = box.getBoundingClientRect();
      const display = parent.closest("h1,h2,h3,.font-display");
      if (display && Math.max(...rects.map((rect) => rect.right)) > edge.right + 1) {
        bad.add(`overflow "${match[0]}" in <${parent.tagName.toLowerCase()}>`);
      }
    }
  }
  return [...bad];
}

/** Runs in the page. The width of each character, and of each word in the h1, in ems. */
function measureHeading() {
  const heading = document.querySelector("h1");
  if (!heading) throw new Error("This page has no h1.");
  const words = heading.textContent.trim().split(/\s+/);
  const probe = heading.cloneNode(false);
  probe.style.cssText =
    "font-size:1000px;position:absolute;width:auto;max-width:none;white-space:pre";
  heading.parentElement.append(probe);
  const ems = (text, times = 1) => {
    probe.textContent = text.repeat(times);
    return Number((probe.getBoundingClientRect().width / 1000 / times).toFixed(3));
  };
  const characters = Array.from({ length: 94 }, (_, i) => String.fromCharCode(33 + i));
  const widths = [...characters, ..."’‘“”–…é"].map((c) => [c, ems(c, 10)]);
  return { widths, words: words.map((word) => [word, ems(word)]) };
}

if (measure) {
  const page = await browser.newPage();
  await page.goto(base + (only[0] ?? "/"), { waitUntil: "load" });
  await page.evaluate(() => document.fonts.ready);
  const { widths, words } = await page.evaluate(measureHeading);
  for (const [text, ems] of [...widths.sort((a, b) => a[1] - b[1]), ...words]) {
    console.log(`${text}\t${ems}`);
  }
  await browser.close();
  process.exit(0);
}

const paths = only.length ? only : await sitePaths();
if (!paths.length) throw new Error("No pages to check.");
const queue = [...paths];
let problems = 0;
await Promise.all(
  Array.from({ length: 4 }, async () => {
    const page = await browser.newPage();
    for (let path = queue.shift(); path; path = queue.shift()) {
      const response = await page.goto(base + path, { waitUntil: "load" });
      if (!response?.ok()) throw new Error(`${path} answered ${response?.status()}`);
      await page.evaluate(() => document.fonts.ready);
      for (const width of WIDTHS) {
        await page.setViewportSize({ width, height: 900 });
        for (const bad of await page.evaluate(findBadWords)) {
          problems++;
          console.log(`${path} at ${width}: ${bad}`);
        }
      }
    }
  }),
);
await browser.close();
console.log(`${paths.length} pages, ${WIDTHS.length} widths, ${problems} problems`);
process.exit(problems ? 1 : 0);
