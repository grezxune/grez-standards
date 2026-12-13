/**
 * The install prompt that Chromium browsers (Chrome, Edge, Samsung Internet, Opera) hand the page
 * through `beforeinstallprompt`, only while the app is installable and not installed.
 */
export type InstallPromptEvent = Event & {
  prompt: () => Promise<unknown>;
  userChoice: Promise<{ outcome: "accepted" | "dismissed"; platform?: string }>;
};

declare global {
  interface Window {
    __appInstallPrompt?: InstallPromptEvent | null;
    __appInstalled?: boolean;
  }
}

/** Fired on window when the captured prompt changes or the browser reports an install. */
export const INSTALL_CHANGE = "app:install-change";

/**
 * Runs while the page parses, from InstallCapture in the root layout, because the browser can fire
 * `beforeinstallprompt` before React loads and a listener added later misses it. preventDefault
 * keeps Chrome's own install bar away, so the person sees one offer, ours, at a calm moment.
 */
export const captureScript = `(function(){var w=window,c="${INSTALL_CHANGE}";w.addEventListener("beforeinstallprompt",function(e){e.preventDefault();w.__appInstallPrompt=e;w.dispatchEvent(new Event(c))});w.addEventListener("appinstalled",function(){w.__appInstallPrompt=null;w.__appInstalled=true;w.dispatchEvent(new Event(c))})})();`;

export function getInstallPrompt(): InstallPromptEvent | null {
  return window.__appInstallPrompt ?? null;
}

/** True once the browser reports that it installed the app during this page's life. */
export function getInstalledNow(): boolean {
  return window.__appInstalled === true;
}

export function subscribeInstallPrompt(onChange: () => void) {
  window.addEventListener(INSTALL_CHANGE, onChange);
  return () => window.removeEventListener(INSTALL_CHANGE, onChange);
}

/**
 * Opens the browser's install dialog and resolves with the answer. A prompt works once, so it is
 * cleared before it opens. Resolves "unavailable" when there is no prompt or the browser refuses it.
 */
export async function runInstallPrompt(): Promise<"accepted" | "dismissed" | "unavailable"> {
  const prompt = getInstallPrompt();
  if (!prompt) return "unavailable";
  window.__appInstallPrompt = null;
  window.dispatchEvent(new Event(INSTALL_CHANGE));
  try {
    await prompt.prompt();
    const { outcome } = await prompt.userChoice;
    return outcome;
  } catch {
    return "unavailable";
  }
}
