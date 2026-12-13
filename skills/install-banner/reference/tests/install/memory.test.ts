import { describe, expect, it } from "vitest";
import { EMPTY_MEMORY, NOT_NOW_LIMIT, SNOOZE_MS, noteEngaged, noteInstalled, noteNotNow, noteStepsDone, parseMemory } from "@/lib/install/memory";
import { decideOffer } from "@/lib/install/offer";

const NOW = Date.UTC(2026, 11, 12);
const DAY = 24 * 60 * 60 * 1000;

describe("parseMemory", () => {
  it("reads a stored record", () => {
    const stored = { engagedAt: 1, notNow: 2, hiddenUntil: 3, installedAt: null };
    expect(parseMemory(JSON.stringify(stored))).toEqual(stored);
  });

  it.each([null, "", "not json", "null", "42", "[]"])("reads %j as a fresh browser", (raw) => {
    expect(parseMemory(raw)).toEqual(EMPTY_MEMORY);
  });

  it("drops fields of the wrong type", () => {
    expect(parseMemory(JSON.stringify({ engagedAt: "yesterday", notNow: 1.5, hiddenUntil: -5, installedAt: 0 }))).toEqual(EMPTY_MEMORY);
    expect(parseMemory(JSON.stringify({ notNow: -1 }))).toEqual(EMPTY_MEMORY);
  });
});

describe("the back-off", () => {
  it("keeps the first engaged moment", () => {
    const once = noteEngaged(EMPTY_MEMORY, NOW);
    expect(noteEngaged(once, NOW + DAY)).toBe(once);
  });

  it("hides for 30 days after Not now", () => {
    const memory = noteNotNow(noteEngaged(EMPTY_MEMORY, NOW), NOW);
    expect(memory).toMatchObject({ notNow: 1, hiddenUntil: NOW + SNOOZE_MS });
    expect(SNOOZE_MS).toBe(30 * DAY);
  });

  it("counts a double tap as one Not now", () => {
    const once = noteNotNow(noteEngaged(EMPTY_MEMORY, NOW), NOW);
    expect(noteNotNow(once, NOW + 50)).toBe(once);
    expect(noteStepsDone(once, NOW + 50)).toBe(once);
  });

  it("hides for 90 days after Done, and counts it as a Not now", () => {
    expect(noteStepsDone(EMPTY_MEMORY, NOW)).toMatchObject({ notNow: 1, hiddenUntil: NOW + 90 * DAY });
  });

  it("stops for good after the third Not now, however long ago", () => {
    let memory = noteEngaged(EMPTY_MEMORY, NOW);
    for (let i = 0; i < NOT_NOW_LIMIT; i++) memory = noteNotNow(memory, NOW + i * SNOOZE_MS * 2);
    const decide = (now: number) =>
      decideOffer({ device: { platform: "ios", inApp: false }, standalone: false, answering: false, oneTap: false, installedNow: false, related: "unsupported", memory, calm: true, now });
    expect(decide(NOW + 10 * 365 * DAY)).toEqual({ show: false, reason: "stopped" });
  });

  it("keeps the first install time", () => {
    const once = noteInstalled(EMPTY_MEMORY, NOW);
    expect(noteInstalled(once, NOW + DAY).installedAt).toBe(NOW);
  });
});
