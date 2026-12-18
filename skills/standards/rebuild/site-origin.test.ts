import { describe, expect, it } from "vitest";

import { siteOrigin } from "./site-origin";

// Copy to the app's src/lib/, beside site-origin.ts.
describe("siteOrigin", () => {
  it("uses the production domain Vercel reports", () => {
    expect(siteOrigin({ VERCEL_PROJECT_PRODUCTION_URL: "client.example.org" })).toBe(
      "https://client.example.org",
    );
  });

  it("drops a scheme or trailing slash if one is present", () => {
    expect(siteOrigin({ VERCEL_PROJECT_PRODUCTION_URL: "https://client.example.org/" })).toBe(
      "https://client.example.org",
    );
  });

  it("falls back to the local dev server outside Vercel", () => {
    expect(siteOrigin({})).toBe("http://localhost:3000");
    expect(siteOrigin({ VERCEL_PROJECT_PRODUCTION_URL: "  " })).toBe("http://localhost:3000");
    expect(siteOrigin({ PORT: "3680" })).toBe("http://localhost:3680");
  });
});
