#!/usr/bin/env node
// Phone check: scrolls each page the way a thumb does on a slow Android phone
// and fails on what makes motion feel broken there.
//
// Usage, against a production build (`next start`) or a preview deployment:
//   bun add -d playwright-core && bunx playwright-core install chromium
//   bun phone-check.mjs <base URL> <path> [path...]
//   bun phone-check.mjs http://localhost:3000 / /about /contact
//
// Each page loads on a 412 by 860 touch screen with a 4x slower CPU, then
// touch-scrolls to the bottom in 650 px swipes. It measures:
//   writes      the most times a script changed one element's style while
//               scrolling. An effect that follows the scroll in script writes
//               its element every frame. A reveal writes its element a few times.
//   long        frames over 100 ms while scrolling.
//   shift       layout shift while scrolling.
//   blank       the tallest band of the window that is blank 150 ms and 800 ms
//               after a swipe but has content once every reveal has finished,
//               as a share of the window. That is a reveal still waiting.
//   toolbar     elements in the page's flow whose layout height changes, and the
//               change in page height, when the window grows by an address bar.
//   stuck       elements in the window that a reveal still hides once the page
//               has settled, at each stop and after a reload halfway down. A
//               reveal that never runs is blank before and after it settles, so
//               the blank measure alone passes it.
// Every page runs twice, the second time with reduced motion on. Many phones
// report it. A component that picks its first frame from that setting draws one
// frame on the server and another on the phone, and React keeps the server's.
// A page fails when any measure is over its limit in LIMITS. The exit status
// is 1 when a page fails. The worst blank frame of each page is saved to the
// folder the last line names.
//
// CHROME_PATH runs an installed Chrome instead of Playwright's Chromium.
import { mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { chromium } from "playwright-core";

const LIMITS = {
  writes: 10, // to one element
  long: 2, // frames over 100 ms
  shift: 0.05,
  blankEarly: 0.25, // of the window, 150 ms after a swipe
  blankLate: 0.15, // of the window, 800 ms after a swipe
  toolbar: 0, // elements resized, and px of page height
  stuck: 0, // elements a reveal still hides once the page has settled
};
const PHONE = { width: 412, height: 860 };
const TOOLBAR = 56; // px the window grows when the address bar hides
const HEADER = 80; // px at the top that a header may cover or uncover
const CPU = 4;

const [base, ...paths] = process.argv.slice(2);
if (!base || paths.length === 0) {
  console.error("usage: phone-check.mjs <base URL> <path> [path...]");
  process.exit(2);
}
const out = join(tmpdir(), `phone-check-${Date.now()}`);
mkdirSync(out, { recursive: true });

// Runs in the page before its own scripts.
const INSTRUMENT = () => {
  const j = (window.__phone = { on: false, writes: 0, long: 0, shift: 0 });
  const counts = new WeakMap();
  new MutationObserver((list) => {
    if (!j.on) return;
    for (const { target } of list) {
      const count = (counts.get(target) ?? 0) + 1;
      counts.set(target, count);
      j.writes = Math.max(j.writes, count);
    }
  }).observe(document, { attributes: true, attributeFilter: ["style"], subtree: true });
  new PerformanceObserver((list) => {
    if (j.on) j.long += list.getEntries().filter((e) => e.duration > 100).length;
  }).observe({ type: "long-animation-frame" });
  new PerformanceObserver((list) => {
    for (const e of list.getEntries()) if (j.on && !e.hadRecentInput) j.shift += e.value;
  }).observe({ type: "layout-shift" });
};

// Layout heights of every element in the page's flow. Fixed and sticky pieces,
// and everything inside them, may follow the visible window. offsetHeight
// leaves out transforms, so a running animation never counts as a resize.
const FLOW_HEIGHTS = () => {
  const heights = [];
  const walk = (el) => {
    if (!(el instanceof HTMLElement)) return;
    const position = getComputedStyle(el).position;
    if (position === "fixed" || position === "sticky" || el.tagName === "DIALOG") return;
    heights.push(el.offsetHeight);
    for (const child of el.children) walk(child);
  };
  walk(document.body);
  // The body, since <html> always reports at least the height of the window.
  return { heights, page: document.body.scrollHeight };
};

const browser = await chromium.launch({
  headless: true,
  ...(process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {}),
});
const lab = await (await browser.newContext()).newPage();

/** For each CSS px row of a screenshot, whether it is one flat tone. */
async function blankRows(png) {
  return lab.evaluate(
    async ({ b64, width, height }) => {
      const img = new Image();
      img.src = `data:image/png;base64,${b64}`;
      await img.decode();
      const canvas = new OffscreenCanvas(width, height);
      const g = canvas.getContext("2d");
      g.drawImage(img, 0, 0, width, height);
      const { data } = g.getImageData(0, 0, width, height);
      const rows = [];
      for (let y = 0; y < height; y++) {
        let lo = 255;
        let hi = 0;
        for (let x = 8; x < width - 8; x++) {
          const i = (y * width + x) * 4;
          const l = 0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2];
          lo = Math.min(lo, l);
          hi = Math.max(hi, l);
        }
        rows.push(hi - lo < 14);
      }
      return rows;
    },
    { b64: png.toString("base64"), ...PHONE },
  );
}

/** Share of the window in the tallest band blank while moving but not once settled. */
function waiting(moving, settled) {
  let best = 0;
  let run = 0;
  for (let y = HEADER; y < PHONE.height; y++) {
    run = moving[y] && !settled[y] ? run + 1 : 0;
    best = Math.max(best, run);
  }
  return best / PHONE.height;
}

/**
 * Elements in the window that a reveal still hides: an inline opacity of 0, an
 * inline clip-path that covers the whole box, or an inline scale of 0. Reveals
 * write these inline, so hover states set in CSS are left out.
 */
const STUCK = (header) => {
  const hidden = (style) => {
    if (style.opacity !== "" && Number(style.opacity) < 0.05) return "opacity";
    const inset = /^inset\(([^)]*)\)/.exec(style.clipPath);
    if (inset) {
      const sides = inset[1].split(" round ")[0].trim().split(/\s+/).map(parseFloat);
      const [top, right = top, bottom = top, left = right] = sides;
      if (top + bottom >= 99.5 || left + right >= 99.5) return "clip-path";
    }
    if (/scale[XY]?\(\s*0(\.0+)?\s*[,)]/.test(style.transform)) return "scale";
    return null;
  };
  const found = [];
  for (const el of document.body.querySelectorAll("[style]")) {
    const why = hidden(el.style);
    if (!why) continue;
    const box = el.getBoundingClientRect();
    if (box.width * box.height < 1000 || box.bottom <= header || box.top >= innerHeight * 0.85) continue;
    if (found.some((f) => f.el.contains(el))) continue;
    found.push({ el, why });
  }
  return found.map(({ el, why }) => {
    const cls = typeof el.className === "string" ? el.className.trim().split(/\s+/)[0] : "";
    return `${el.tagName.toLowerCase()}${cls ? "." + cls : ""} (${why})`;
  });
};

const results = [];
const runs = paths.flatMap((path) => [
  { path, reduced: false },
  { path, reduced: true },
]);
for (const { path, reduced } of runs) {
  const context = await browser.newContext({
    viewport: PHONE,
    reducedMotion: reduced ? "reduce" : "no-preference",
    deviceScaleFactor: 2,
    isMobile: true,
    hasTouch: true,
    userAgent:
      "Mozilla/5.0 (Linux; Android 15; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36",
  });
  await context.addInitScript(INSTRUMENT);
  const page = await context.newPage();
  const cdp = await context.newCDPSession(page);
  await page.goto(base + path, { waitUntil: "load" });
  await page.waitForTimeout(2500);

  // The window growing by an address bar, at a few points down the page.
  let resized = 0;
  let grew = 0;
  for (const share of [0, 0.3, 0.6]) {
    await page.evaluate(
      (f) =>
        window.scrollTo({ top: (document.documentElement.scrollHeight - innerHeight) * f, behavior: "instant" }),
      share,
    );
    await page.waitForTimeout(300);
    const before = await page.evaluate(FLOW_HEIGHTS);
    await page.setViewportSize({ width: PHONE.width, height: PHONE.height + TOOLBAR });
    await page.waitForTimeout(300);
    const after = await page.evaluate(FLOW_HEIGHTS);
    await page.setViewportSize(PHONE);
    await page.waitForTimeout(300);
    if (before.heights.length === after.heights.length) {
      resized = Math.max(
        resized,
        before.heights.filter((h, i) => Math.abs(h - after.heights[i]) > 1).length,
      );
    }
    grew = Math.max(grew, Math.abs(after.page - before.page));
  }
  await page.evaluate(() => window.scrollTo({ top: 0, behavior: "instant" }));
  await page.waitForTimeout(500);

  // A screenshot fires resize work on some pages, so measures pause for it.
  const shot = async () => {
    await page.evaluate(() => (window.__phone.on = false));
    const png = await page.screenshot({ scale: "css" });
    await page.evaluate(() => (window.__phone.on = true));
    return png;
  };

  // Touch-scroll to the bottom, looking 150 ms and 800 ms after each swipe.
  await cdp.send("Emulation.setCPUThrottlingRate", { rate: CPU });
  const stops = [];
  await page.evaluate(() => (window.__phone.on = true));
  for (let i = 0; i < 80; i++) {
    const end = await page.evaluate(
      () => scrollY + innerHeight >= document.documentElement.scrollHeight - 4,
    );
    if (end) break;
    await cdp.send("Input.synthesizeScrollGesture", {
      x: PHONE.width / 2,
      y: 640,
      yDistance: -650,
      speed: 1400,
      gestureSourceType: "touch",
    });
    const y = await page.evaluate(() => Math.round(scrollY));
    await page.waitForTimeout(150);
    const early = await shot();
    await page.waitForTimeout(650);
    stops.push({ y, early, late: await shot() });
  }
  const metrics = await page.evaluate(() => {
    window.__phone.on = false;
    return window.__phone;
  });
  await cdp.send("Emulation.setCPUThrottlingRate", { rate: 1 });

  // Every reveal has run by now, so each stop again shows its settled state.
  let blankEarly = 0;
  let blankLate = 0;
  const stuck = new Set();
  const slug =
    (path === "/" ? "home" : path.replace(/^\//, "").replaceAll("/", "_")) +
    (reduced ? "-reduced" : "");
  for (const stop of stops) {
    await page.evaluate((y) => window.scrollTo({ top: y, behavior: "instant" }), stop.y);
    await page.waitForTimeout(1800);
    for (const el of await page.evaluate(STUCK, HEADER)) stuck.add(el);
    const settled = await blankRows(await page.screenshot({ scale: "css" }));
    const early = waiting(await blankRows(stop.early), settled);
    const late = waiting(await blankRows(stop.late), settled);
    if (Math.max(early, late) > Math.max(blankEarly, blankLate)) {
      writeFileSync(join(out, `${slug}-blank.png`), early >= late ? stop.early : stop.late);
    }
    blankEarly = Math.max(blankEarly, early);
    blankLate = Math.max(blankLate, late);
  }

  // A reload halfway down, where the browser puts the page back in place.
  const middle = stops[Math.floor(stops.length / 2)];
  if (middle) {
    await page.evaluate((y) => window.scrollTo({ top: y, behavior: "instant" }), middle.y);
    await page.waitForTimeout(500);
    await page.reload({ waitUntil: "load" });
    await page.waitForTimeout(3000);
    for (const el of await page.evaluate(STUCK, HEADER)) stuck.add(`${el} after reload`);
  }
  await context.close();

  const row = {
    path: reduced ? `${path} (reduced motion)` : path,
    writes: metrics.writes,
    long: metrics.long,
    shift: Number(metrics.shift.toFixed(3)),
    "blank 150ms": `${Math.round(blankEarly * 100)}%`,
    "blank 800ms": `${Math.round(blankLate * 100)}%`,
    toolbar: `${resized} el, ${grew} px`,
    stuck: stuck.size,
  };
  const failed = [
    row.writes > LIMITS.writes && "writes",
    row.long > LIMITS.long && "long",
    row.shift > LIMITS.shift && "shift",
    blankEarly > LIMITS.blankEarly && "blank 150ms",
    blankLate > LIMITS.blankLate && "blank 800ms",
    (resized > LIMITS.toolbar || grew > LIMITS.toolbar) && "toolbar",
    stuck.size > LIMITS.stuck && "stuck",
  ].filter(Boolean);
  results.push({ ...row, result: failed.length ? `FAIL ${failed.join(", ")}` : "PASS" });
  if (stuck.size) console.log(`${row.path} stuck: ${[...stuck].join(", ")}`);
}
await browser.close();

console.table(results);
console.log(`Worst blank frames: ${out}`);
process.exit(results.some((r) => r.result !== "PASS") ? 1 : 0);
