"use client";

import { useEffect } from "react";

/**
 * Pins `--screen`, the app's stand-in for 100svh, in pixels on touch screens.
 * Some phone browsers change svh as the address bar hides. Anything sized from
 * it then resizes mid-scroll: a full-height hero zooms its photo, and a tall
 * section grows and moves the page under the thumb. The lock measures svh once
 * and measures again only when the width changes, such as a turn of the phone.
 * With a mouse, `--screen` stays 100svh, so a window resize still sizes the page.
 *
 * Render it once, first in the root layout's body. The theme CSS sets
 * `html { --screen: 100svh; }` in its base layer.
 */
export function ScreenLock() {
  useEffect(() => {
    if (!window.matchMedia("(pointer: coarse)").matches) return;
    const root = document.documentElement;
    const probe = document.createElement("div");
    probe.style.cssText =
      "position:fixed;top:0;left:0;width:0;height:100svh;visibility:hidden;pointer-events:none";
    let width = -1;
    let frame = 0;
    // Read the width a frame after the event, once the new layout has settled.
    const lock = () => {
      if (root.clientWidth === width) return;
      width = root.clientWidth;
      document.body.append(probe);
      root.style.setProperty("--screen", `${probe.getBoundingClientRect().height}px`);
      probe.remove();
    };
    const onResize = () => {
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(lock);
    };
    lock();
    window.addEventListener("resize", onResize);
    screen.orientation?.addEventListener("change", onResize);
    return () => {
      window.removeEventListener("resize", onResize);
      screen.orientation?.removeEventListener("change", onResize);
      cancelAnimationFrame(frame);
      root.style.removeProperty("--screen");
    };
  }, []);
  return null;
}
