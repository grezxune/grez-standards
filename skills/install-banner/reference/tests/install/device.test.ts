import { describe, expect, it } from "vitest";
import { detectDevice, isStandalone } from "@/lib/install/device";

const UA = {
  iphoneSafari: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1",
  iphoneChrome: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/143.0.7499.92 Mobile/15E148 Safari/604.1",
  ipadDesktopMode: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Safari/605.1.15",
  androidChrome: "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36",
  samsung: "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) SamsungBrowser/29.0 Chrome/136.0.0.0 Mobile Safari/537.36",
  firefoxAndroid: "Mozilla/5.0 (Android 16; Mobile; rv:146.0) Gecko/146.0 Firefox/146.0",
  androidWebView: "Mozilla/5.0 (Linux; Android 10; K; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/143.0.0.0 Mobile Safari/537.36",
  instagramIos: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Instagram 400.0.0.0.0",
  facebookIos: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 [FBAN/FBIOS;FBAV/500.0.0.0]",
  tiktokIos: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 musical_ly_42.0.0 BytedanceWebview/d8a21c6",
  googleAppIos: "Mozilla/5.0 (iPhone; CPU iPhone OS 26_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) GSA/400.0.0 Mobile/15E148 Safari/604.1",
  macSafari: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Safari/605.1.15",
  windowsChrome: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36",
};

describe("detectDevice", () => {
  it.each([
    ["iPhone Safari", UA.iphoneSafari, 5, "ios"],
    ["iPhone Chrome", UA.iphoneChrome, 5, "ios"],
    ["iPad asking for the desktop site", UA.ipadDesktopMode, 5, "ios"],
    ["Android Chrome", UA.androidChrome, 5, "android"],
    ["Samsung Internet", UA.samsung, 5, "android"],
    ["Firefox on Android", UA.firefoxAndroid, 5, "android"],
    ["a Mac", UA.macSafari, 0, "desktop"],
    ["Windows Chrome", UA.windowsChrome, 0, "desktop"],
  ] as const)("reads %s as %s", (_name, ua, touch, platform) => {
    expect(detectDevice(ua, touch)).toEqual({ platform, inApp: false });
  });

  it.each([
    ["an Android WebView", UA.androidWebView],
    ["Instagram on iOS", UA.instagramIos],
    ["Facebook on iOS", UA.facebookIos],
    ["TikTok on iOS", UA.tiktokIos],
    ["the Google app on iOS", UA.googleAppIos],
  ])("marks %s as an in-app browser", (_name, ua) => {
    expect(detectDevice(ua, 5).inApp).toBe(true);
  });
});

function fakeWindow({ standalone, modes = [] }: { standalone?: boolean; modes?: string[] }) {
  return {
    navigator: { standalone },
    matchMedia: (query: string) => ({ matches: modes.some((mode) => query.includes(mode)) }),
  } as unknown as Window;
}

describe("isStandalone", () => {
  it("is true in an iOS home screen app", () => {
    expect(isStandalone(fakeWindow({ standalone: true }))).toBe(true);
  });

  it.each(["standalone", "fullscreen", "minimal-ui", "window-controls-overlay"])("is true in display-mode %s", (mode) => {
    expect(isStandalone(fakeWindow({ modes: [mode] }))).toBe(true);
  });

  it("is false in a browser tab", () => {
    expect(isStandalone(fakeWindow({ standalone: false }))).toBe(false);
  });
});
