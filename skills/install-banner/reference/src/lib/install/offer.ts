import type { InstallDevice } from "./device";
import { NOT_NOW_LIMIT, type InstallMemory } from "./memory";

/** What the Chromium related-apps check says about an installed copy of the app. */
export type RelatedCheck = "installed" | "missing" | "checking" | "unsupported";

/**
 * How long a browser that fires `beforeinstallprompt` gets to fire it after the page loads, before
 * the banner falls back to steps. Without it, Chrome users would see Show me how turn into Install
 * under their thumb a moment later.
 */
export const PROMPT_GRACE_MS = 4000;

/**
 * Folds the related-apps answer and the grace window into one value for decideOffer. `answer` is
 * null until the check returns. An installed copy counts at once; a missing one waits out the grace.
 */
export function relatedState({ needed, answer, firesPrompt, graceOver }: { needed: boolean; answer: Exclude<RelatedCheck, "checking"> | null; firesPrompt: boolean; graceOver: boolean }): RelatedCheck {
  if (!needed) return "unsupported";
  if (answer === null) return "checking";
  if (answer === "installed") return "installed";
  return firesPrompt && !graceOver ? "checking" : answer;
}

export interface OfferInputs {
  /** Null while rendering on the server, before the browser is known. */
  device: InstallDevice | null;
  /** The page is running as the installed app. */
  standalone: boolean;
  /** The browser handed over its install prompt, so Install works in one tap. */
  oneTap: boolean;
  /** The browser reported an install during this page's life. */
  installedNow: boolean;
  related: RelatedCheck;
  memory: InstallMemory;
  /** The current screen is calm enough for an offer. */
  calm: boolean;
  /** The browser's install dialog is open. */
  answering: boolean;
  now: number;
}

export type HideReason =
  | "server"
  | "standalone"
  | "answering"
  | "in-app-browser"
  | "installed"
  | "desktop"
  | "busy-screen"
  | "not-engaged"
  | "stopped"
  | "snoozed"
  | "checking";

export type InstallOffer =
  | { show: false; reason: HideReason }
  | { show: true; how: "one-tap" | "steps"; platform: "ios" | "android" };

/**
 * Decides whether to offer the app, and how. The first reason that applies wins, and each one is
 * named so a test can say why the offer stayed hidden.
 */
export function decideOffer(input: OfferInputs): InstallOffer {
  const { device, memory } = input;
  if (!device) return { show: false, reason: "server" };
  if (input.standalone) return { show: false, reason: "standalone" };
  if (input.answering) return { show: false, reason: "answering" };
  if (device.inApp) return { show: false, reason: "in-app-browser" };
  if (input.installedNow || memory.installedAt !== null || input.related === "installed") return { show: false, reason: "installed" };
  if (device.platform === "desktop") return { show: false, reason: "desktop" };
  if (!input.calm) return { show: false, reason: "busy-screen" };
  if (memory.engagedAt === null) return { show: false, reason: "not-engaged" };
  if (memory.notNow >= NOT_NOW_LIMIT) return { show: false, reason: "stopped" };
  if (memory.hiddenUntil !== null && memory.hiddenUntil > input.now) return { show: false, reason: "snoozed" };
  if (input.oneTap) return { show: true, how: "one-tap", platform: device.platform };
  if (input.related === "checking") return { show: false, reason: "checking" };
  return { show: true, how: "steps", platform: device.platform };
}
