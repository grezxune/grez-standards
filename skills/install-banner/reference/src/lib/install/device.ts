/** The browser this page runs in, as far as installing goes. */
export interface InstallDevice {
  platform: "ios" | "android" | "desktop";
  /** A built-in browser inside another app, such as Instagram's, which cannot install a site. */
  inApp: boolean;
}

// Apps whose built-in browser has no Add to Home Screen, by the token each puts in its user agent. wv marks
// any Android WebView, which covers most Android apps. On iOS each app has to be named.
const IN_APP =
  /FBAN|FBAV|FB_IAB|Instagram|LinkedInApp|Snapchat|TikTok|musical_ly|trill_|BytedanceWebview|Pinterest|Line\/|Twitter|MicroMessenger|GSA\/|; wv\)/i;

/**
 * Reads the platform from the user agent. iPads ask for desktop sites, so Safari there reports a
 * Mac, and only the touch screen gives it away: no Mac has one.
 */
export function detectDevice(userAgent: string, maxTouchPoints = 0): InstallDevice {
  const inApp = IN_APP.test(userAgent);
  if (/Android/i.test(userAgent)) return { platform: "android", inApp };
  if (/iPhone|iPad|iPod/i.test(userAgent)) return { platform: "ios", inApp };
  if (/Macintosh/i.test(userAgent) && maxTouchPoints > 1) return { platform: "ios", inApp };
  return { platform: "desktop", inApp };
}

const STANDALONE = ["(display-mode: standalone)", "(display-mode: fullscreen)", "(display-mode: minimal-ui)", "(display-mode: window-controls-overlay)"];

/** True when the page runs as the installed app rather than in a browser tab. */
export function isStandalone(win: Window): boolean {
  const nav = win.navigator as Navigator & { standalone?: boolean };
  if (nav.standalone === true) return true;
  return STANDALONE.some((query) => win.matchMedia(query).matches);
}

/** Calls back when the page moves into or out of the installed app's window. */
export function subscribeStandalone(win: Window, onChange: () => void) {
  const lists = STANDALONE.map((query) => win.matchMedia(query));
  lists.forEach((list) => list.addEventListener("change", onChange));
  return () => lists.forEach((list) => list.removeEventListener("change", onChange));
}
