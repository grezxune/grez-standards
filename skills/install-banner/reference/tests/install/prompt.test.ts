import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { INSTALL_CHANGE, captureScript, getInstallPrompt, getInstalledNow, runInstallPrompt, type InstallPromptEvent } from "@/lib/install/prompt";

/** A window stand-in: the capture script only needs events and two properties. */
function installFakeWindow() {
  const win = new EventTarget() as EventTarget & Window;
  vi.stubGlobal("window", win);
  // The script reads `window` as a free name, the way it does in a page.
  new Function(captureScript)();
  return win;
}

function browserPrompt(outcome: "accepted" | "dismissed") {
  return Object.assign(new Event("beforeinstallprompt", { cancelable: true }), {
    prompt: vi.fn().mockResolvedValue(undefined),
    userChoice: Promise.resolve({ outcome, platform: "web" }),
  }) as InstallPromptEvent;
}

let win: EventTarget & Window;
beforeEach(() => {
  win = installFakeWindow();
});
afterEach(() => {
  vi.unstubAllGlobals();
});

describe("the capture script", () => {
  it("keeps the browser's prompt, turns off its own install bar, and says so", () => {
    const changed = vi.fn();
    win.addEventListener(INSTALL_CHANGE, changed);
    const event = browserPrompt("accepted");
    win.dispatchEvent(event);
    expect(event.defaultPrevented).toBe(true);
    expect(getInstallPrompt()).toBe(event);
    expect(changed).toHaveBeenCalledOnce();
  });

  it("drops the prompt and notes the install when the browser installs", () => {
    win.dispatchEvent(browserPrompt("accepted"));
    win.dispatchEvent(new Event("appinstalled"));
    expect(getInstallPrompt()).toBeNull();
    expect(getInstalledNow()).toBe(true);
  });
});

describe("runInstallPrompt", () => {
  it("opens the dialog once and reports the answer", async () => {
    const event = browserPrompt("dismissed");
    win.dispatchEvent(event);
    await expect(runInstallPrompt()).resolves.toBe("dismissed");
    expect(event.prompt).toHaveBeenCalledOnce();
    // A prompt works once. The next tap has nothing to open.
    expect(getInstallPrompt()).toBeNull();
    await expect(runInstallPrompt()).resolves.toBe("unavailable");
  });

  it("calls prompt() before its first await, so the click's user activation still holds", async () => {
    const event = browserPrompt("accepted");
    win.dispatchEvent(event);
    const answer = runInstallPrompt();
    // Chrome refuses prompt() once the click's task has ended. It must already have run here.
    expect(event.prompt).toHaveBeenCalledOnce();
    await expect(answer).resolves.toBe("accepted");
  });

  it("reports unavailable when the browser refuses to open it", async () => {
    const event = browserPrompt("accepted");
    event.prompt = vi.fn().mockRejectedValue(new DOMException("no gesture", "NotAllowedError"));
    win.dispatchEvent(event);
    await expect(runInstallPrompt()).resolves.toBe("unavailable");
  });
});
