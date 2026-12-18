import { readdirSync, readFileSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";

import { describe, expect, it } from "vitest";

/*
 * Every asset lives in this repo and is served by this app. The old site's
 * hosts never appear in the source, because the client's domain serves the
 * old site until it points at this app. Absolute URLs come from SITE_ORIGIN
 * in site-origin.ts.
 *
 * Copy to the app's src/lib/ and set CLIENT_DOMAIN. Keep the domain here after
 * the switch too: SITE_ORIGIN builds every URL on it.
 */
const CLIENT_DOMAIN = "example.com";

// The app's root folder: two levels up from src/lib/.
const ROOT = fileURLToPath(new URL("../..", import.meta.url));
// Dependencies, build output, and every dot folder, such as .next, stay out.
const SKIPPED = new Set(["node_modules", "out", "dist", "build", "coverage"]);
const SCANNED = /\.([cm]?[jt]sx?|css|scss|json|svg|txt|html?|xml|mdx|webmanifest)$/;
const TESTS = /\.(test|spec)\.[cm]?[jt]sx?$/;

const escaped = CLIENT_DOMAIN.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const OLD_SITE = [
  // A URL on the client's domain or one of its subdomains. An email address
  // on the domain is fine.
  new RegExp(`https?://([a-z0-9-]+\\.)*${escaped}(?![a-z0-9-])`, "i"),
  // Hosts that site builders serve a site's files from. Add the old site's
  // own asset hosts when its builder is missing here.
  /\b(wix|wixstatic|wixsite|parastorage|filesusr)\.com\b/i, // Wix
  /\b(squarespace|squarespace-cdn|sqspcdn)\.com\b/i, // Squarespace
  /\bwsimg\.com\b/i, // GoDaddy
  /\b(weebly|editmysite)\.com\b/i, // Weebly and Square Online
  /\b(webflow|website-files)\.com\b/i, // Webflow
  /\bcdn\.shopify\.com\b/i, // Shopify
  /\b(wordpress|wp)\.com\b/i, // WordPress.com
];

// An image, video, font, or stylesheet loaded from another host. A link to a
// social profile or a review loads nothing, so it is fine.
const REMOTE_ASSET = [
  /(\bsrc|\bsrcset|\bposter)\s*[=:]\s*\{?\s*["'`]https?:\/\//i,
  /url\(\s*["']?https?:\/\//i,
  /@import\s+["']https?:\/\//i,
  /<link\b[^>]*\bhref\s*=\s*\{?\s*["'`]https?:\/\//i,
];

// next/image loads from another host only when next.config allows one.
const REMOTE_IMAGES = [/\bremotePatterns\b/, /\bimages\s*:\s*\{[^}]*\bdomains\s*:/];

function files(folder: string): string[] {
  return readdirSync(folder, { withFileTypes: true }).flatMap((entry) => {
    const path = join(folder, entry.name);
    if (entry.isDirectory()) return SKIPPED.has(entry.name) || entry.name.startsWith(".") ? [] : files(path);
    return SCANNED.test(entry.name) && !TESTS.test(entry.name) ? [path] : [];
  });
}

const SOURCES = files(ROOT).map((path) => ({
  file: relative(ROOT, path),
  text: readFileSync(path, "utf8"),
}));
const CONFIGS = SOURCES.filter(({ file }) => /^next\.config\.[cm]?[jt]s$/.test(file));

describe("own assets", () => {
  it("scans the app's source", () => {
    // A wrong ROOT finds nothing, and every other check passes.
    expect(SOURCES.length).toBeGreaterThan(10);
  });

  it.each(SOURCES)("$file never names the old site", ({ text }) => {
    for (const pattern of OLD_SITE) expect(text).not.toMatch(pattern);
  });

  it.each(SOURCES)("$file loads no content from another host", ({ text }) => {
    for (const pattern of REMOTE_ASSET) expect(text).not.toMatch(pattern);
  });

  it("next.config lets next/image load from no other host", () => {
    for (const { text } of CONFIGS) {
      for (const pattern of REMOTE_IMAGES) expect(text).not.toMatch(pattern);
    }
  });
});
