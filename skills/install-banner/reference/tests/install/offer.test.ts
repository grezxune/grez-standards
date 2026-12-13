import { describe, expect, it } from "vitest";
import { isCalmPath } from "@/lib/install/calm";
import { EMPTY_MEMORY, NOT_NOW_LIMIT, SNOOZE_MS, type InstallMemory } from "@/lib/install/memory";
import { decideOffer, relatedState, type OfferInputs } from "@/lib/install/offer";

const NOW = Date.UTC(2026, 11, 12);
const ENGAGED: InstallMemory = { ...EMPTY_MEMORY, engagedAt: NOW - 1000 };

/** A phone that is ready for an offer. Each test changes one thing. */
function inputs(change: Partial<OfferInputs> = {}): OfferInputs {
  return {
    device: { platform: "android", inApp: false },
    standalone: false,
    answering: false,
    oneTap: false,
    installedNow: false,
    related: "missing",
    memory: ENGAGED,
    calm: true,
    now: NOW,
    ...change,
  };
}

describe("decideOffer shows", () => {
  it("one tap when the browser handed over its prompt", () => {
    expect(decideOffer(inputs({ oneTap: true }))).toEqual({ show: true, how: "one-tap", platform: "android" });
  });

  it("the steps on Android without a prompt, once Chrome says the app is missing", () => {
    expect(decideOffer(inputs())).toEqual({ show: true, how: "steps", platform: "android" });
  });

  it("the steps on iOS, where no browser can tell", () => {
    expect(decideOffer(inputs({ device: { platform: "ios", inApp: false }, related: "unsupported" }))).toEqual({ show: true, how: "steps", platform: "ios" });
  });

  it("again once a snooze runs out", () => {
    const memory = { ...ENGAGED, notNow: 1, hiddenUntil: NOW - 1 };
    expect(decideOffer(inputs({ memory })).show).toBe(true);
  });

  it("one tap while Chrome's related-apps check is still out, since the prompt already says the app is missing", () => {
    expect(decideOffer(inputs({ oneTap: true, related: "checking" })).show).toBe(true);
  });
});

describe("decideOffer hides", () => {
  it.each<[string, Partial<OfferInputs>, string]>([
    ["on the server", { device: null }, "server"],
    ["inside the installed app", { standalone: true }, "standalone"],
    ["while the browser's dialog is open", { answering: true, oneTap: true }, "answering"],
    ["in an in-app browser", { device: { platform: "ios", inApp: true } }, "in-app-browser"],
    ["after the browser reports an install", { installedNow: true }, "installed"],
    ["after an install this browser remembers", { memory: { ...ENGAGED, installedAt: NOW - 5 } }, "installed"],
    ["when Chrome finds the app installed", { related: "installed" }, "installed"],
    ["on desktop, even with a prompt", { device: { platform: "desktop", inApp: false }, oneTap: true }, "desktop"],
    ["on a busy screen", { calm: false, oneTap: true }, "busy-screen"],
    ["before the person has played", { memory: EMPTY_MEMORY, oneTap: true }, "not-engaged"],
    ["after the last Not now", { memory: { ...ENGAGED, notNow: NOT_NOW_LIMIT }, oneTap: true }, "stopped"],
    ["during a snooze", { memory: { ...ENGAGED, notNow: 1, hiddenUntil: NOW + SNOOZE_MS }, oneTap: true }, "snoozed"],
    ["while Chrome checks for an installed copy", { related: "checking" }, "checking"],
  ])("%s", (_name, change, reason) => {
    expect(decideOffer(inputs(change))).toEqual({ show: false, reason });
  });

  it("inside the installed app before anything else, even with every other signal set", () => {
    expect(decideOffer(inputs({ standalone: true, device: { platform: "desktop", inApp: true }, memory: EMPTY_MEMORY }))).toEqual({ show: false, reason: "standalone" });
  });
});

describe("relatedState", () => {
  const base = { needed: true, answer: "missing" as const, firesPrompt: true, graceOver: true };

  it("skips the check where it isn't needed", () => {
    expect(relatedState({ ...base, needed: false })).toBe("unsupported");
  });

  it("waits for the answer", () => {
    expect(relatedState({ ...base, answer: null })).toBe("checking");
  });

  it("trusts an installed copy at once", () => {
    expect(relatedState({ ...base, answer: "installed", graceOver: false })).toBe("installed");
  });

  it("gives a browser that fires the install event its grace before settling on steps", () => {
    expect(relatedState({ ...base, graceOver: false })).toBe("checking");
    expect(relatedState(base)).toBe("missing");
  });

  it("settles at once in a browser with no install event, such as Firefox", () => {
    expect(relatedState({ ...base, answer: "unsupported", firesPrompt: false, graceOver: false })).toBe("unsupported");
  });
});

describe("isCalmPath", () => {
  it.each(["/play", "/games", "/games/fibbage", "/decks", "/decks/party", "/history", "/history/abc"])("offers on %s", (path) => {
    expect(isCalmPath(path)).toBe(true);
  });

  it.each(["/", "/play/create", "/join", "/join/KRBL", "/room/KRBL", "/sign-in", "/pricing", "/profile/update", "/playground", "/gamesx"])("stays clear of %s", (path) => {
    expect(isCalmPath(path)).toBe(false);
  });
});
