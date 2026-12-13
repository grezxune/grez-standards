"use client";

import { useState } from "react";
import { usePathname } from "next/navigation";
import { Mark } from "@/components/ui/brand";
import { Button } from "@/components/ui/button";
import { FloatingBanner } from "@/components/ui/floating-banner";
import { useInstallOffer } from "@/hooks/use-install-offer";
import type { InstallOffer } from "@/lib/install/offer";
import { isCalmPath } from "@/lib/install/calm";
import { InstallSteps } from "./install-steps";

/**
 * Offers the app on calm screens to people who have played a game here. Chromium browsers install in
 * one tap. Every other browser, and all of iOS, gets the menu steps. Mount once, in the providers.
 */
export function InstallBanner() {
  const pathname = usePathname();
  const { offer, install, dismiss, finish } = useInstallOffer(isCalmPath(pathname));
  const [stepsOpen, setStepsOpen] = useState(false);
  // The card keeps its last content while it animates out, so it leaves whole instead of collapsing.
  const [shown, setShown] = useState<Extract<InstallOffer, { show: true }> | null>(null);
  // Open steps stay put if the browser's prompt arrives while someone reads them.
  const reading = stepsOpen && shown?.how === "steps";
  if (offer.show && !reading && (shown?.how !== offer.how || shown.platform !== offer.platform)) setShown(offer);

  // A card on its way out ignores taps, so a double tap never counts twice.
  const close = () => {
    if (!offer.show) return;
    setStepsOpen(false);
    dismiss();
  };

  const done = () => {
    if (!offer.show) return;
    setStepsOpen(false);
    finish();
  };

  let actions = null;
  if (shown && shown.how === "steps" && stepsOpen) {
    actions = (
      <Button variant="secondary" size="sm" onClick={done}>
        Done
      </Button>
    );
  } else if (shown) {
    actions = (
      <>
        <Button variant="ghost" size="sm" onClick={close}>
          Not now
        </Button>
        {shown.how === "one-tap" ? (
          <Button variant="pop" size="sm" onClick={() => {
              if (offer.show) void install();
            }}
          >
            Install
          </Button>
        ) : (
          <Button variant="pop" size="sm" onClick={() => setStepsOpen(true)}>
            Show me how
          </Button>
        )}
      </>
    );
  }

  return (
    <FloatingBanner
      open={offer.show}
      title="Put Rumpus on your home screen"
      description="Open it in one tap at the next party. No app store, nothing to download."
      media={<Mark size="md" />}
      actions={actions}
      onClose={close}
    >
      {shown && shown.how === "steps" && stepsOpen ? <InstallSteps platform={shown.platform} /> : null}
    </FloatingBanner>
  );
}
