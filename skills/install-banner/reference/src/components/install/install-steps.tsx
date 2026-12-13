import type { ReactNode } from "react";
import { EllipsisVertical, Share } from "lucide-react";
import { InlineIcon, List } from "@/components/ui/text";

// Every iOS browser adds to the home screen from the Share sheet. Safari's compact tab bar keeps Share behind •••.
// Since iOS 26 the sheet adds a web app by default, through an Open as Web App switch that starts on.
const IOS: ReactNode[] = [
  <>
    Tap Share <InlineIcon icon={<Share />} label="Share" />. If you don&apos;t see it, tap ••• first.
  </>,
  "Scroll down and tap Add to Home Screen.",
  "Leave Open as Web App on if you see it, then tap Add.",
];

// Android browsers name the menu item differently, so the steps name each one.
const ANDROID: ReactNode[] = [
  <>
    Open the browser menu <InlineIcon icon={<EllipsisVertical />} label="Menu" />.
  </>,
  "Tap Install app or Add to Home screen. In Samsung Internet, tap Add page to first.",
  "Tap Install or Add.",
];

/** How to add Rumpus from the browser menu, for browsers with no one-tap install. */
export function InstallSteps({ platform }: { platform: "ios" | "android" }) {
  return <List marker="number" size="sm" items={platform === "ios" ? IOS : ANDROID} />;
}
