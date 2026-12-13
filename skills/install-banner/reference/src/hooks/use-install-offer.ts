"use client";

import { useCallback, useEffect, useRef, useState, useSyncExternalStore } from "react";
import { detectDevice, isStandalone, subscribeStandalone, type InstallDevice } from "@/lib/install/device";
import { installMemory, noteInstalled, noteNotNow, noteStepsDone } from "@/lib/install/memory";
import { PROMPT_GRACE_MS, decideOffer, relatedState, type InstallOffer, type RelatedCheck } from "@/lib/install/offer";
import { getInstalledNow, getInstallPrompt, runInstallPrompt, subscribeInstallPrompt } from "@/lib/install/prompt";
import { checkRelatedApps } from "@/lib/install/related";

const noSubscribe = () => () => {};
let device: InstallDevice | null = null;
const readDevice = () => (device ??= detectDevice(navigator.userAgent, navigator.maxTouchPoints));
const readStandalone = () => isStandalone(window);
const watchStandalone = (onChange: () => void) => subscribeStandalone(window, onChange);
const readOneTap = () => getInstallPrompt() !== null;
const readFiresPrompt = () => "onbeforeinstallprompt" in window;
// The clock moves in whole hours, which is fine-grained enough for a 30-day snooze and keeps the snapshot stable.
const HOUR_MS = 60 * 60 * 1000;
const readHour = () => Math.floor(Date.now() / HOUR_MS) * HOUR_MS;

export interface InstallOfferState {
  offer: InstallOffer;
  /** Opens the browser's install dialog. Falls back to the steps when the browser refuses. */
  install: () => Promise<void>;
  /** Not now: hides the offer for 30 days, and for good after the third time. */
  dismiss: () => void;
  /** Done after reading the steps: hides the offer for 90 days. Counts as a Not now. */
  finish: () => void;
}

/**
 * Whether to offer the app on this screen, and how. Reads only browser state, so the server and the
 * first client render agree on no offer, and the offer appears after hydration with no flash.
 */
export function useInstallOffer(calm: boolean): InstallOfferState {
  const device = useSyncExternalStore(noSubscribe, readDevice, () => null);
  const standalone = useSyncExternalStore(watchStandalone, readStandalone, () => false);
  const oneTap = useSyncExternalStore(subscribeInstallPrompt, readOneTap, () => false);
  const installedNow = useSyncExternalStore(subscribeInstallPrompt, getInstalledNow, () => false);
  const memory = useSyncExternalStore(installMemory.subscribe, installMemory.get, installMemory.getServer);
  const now = useSyncExternalStore(noSubscribe, readHour, () => 0);
  const firesPrompt = useSyncExternalStore(noSubscribe, readFiresPrompt, () => false);
  const [checked, setChecked] = useState<Exclude<RelatedCheck, "checking"> | null>(null);
  const [graceOver, setGraceOver] = useState(false);
  const installing = useRef(false);
  const [refused, setRefused] = useState(false);
  const [answering, setAnswering] = useState(false);

  // Only Android browsers can say whether the app is installed. Ask once, and only when it matters.
  const needsCheck = device?.platform === "android" && !standalone && !oneTap;
  useEffect(() => {
    if (!needsCheck || checked !== null) return;
    let live = true;
    void checkRelatedApps(navigator).then((answer) => {
      if (live) setChecked(answer);
    });
    return () => {
      live = false;
    };
  }, [needsCheck, checked]);

  // A browser that fires the install event gets a moment to fire it before the banner settles on steps.
  useEffect(() => {
    if (!needsCheck || !firesPrompt) return;
    const timer = setTimeout(() => setGraceOver(true), PROMPT_GRACE_MS);
    return () => clearTimeout(timer);
  }, [needsCheck, firesPrompt]);

  // The browser reports an install from its own menu too, not only from our button.
  useEffect(() => {
    if (installedNow) installMemory.update((m) => noteInstalled(m, Date.now()));
  }, [installedNow]);

  const related = relatedState({ needed: needsCheck, answer: checked, firesPrompt, graceOver });
  const offer = decideOffer({ device, standalone, answering, oneTap: oneTap && !refused, installedNow, related, memory, calm, now });

  const install = useCallback(async () => {
    // One dialog at a time: a second tap while the first is opening does nothing.
    if (installing.current) return;
    installing.current = true;
    // The browser's dialog takes over. The banner steps aside until the answer is in.
    setAnswering(true);
    const answer = await runInstallPrompt();
    if (answer === "accepted") installMemory.update((m) => noteInstalled(m, Date.now()));
    else if (answer === "dismissed") installMemory.update((m) => noteNotNow(m, Date.now()));
    else setRefused(true);
    setAnswering(false);
    installing.current = false;
  }, []);

  const dismiss = useCallback(() => installMemory.update((m) => noteNotNow(m, Date.now())), []);
  const finish = useCallback(() => installMemory.update((m) => noteStepsDone(m, Date.now())), []);

  return { offer, install, dismiss, finish };
}
