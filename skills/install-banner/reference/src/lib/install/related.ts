import type { RelatedCheck } from "./offer";

type RelatedApp = { platform: string; url?: string; id?: string };
type RelatedNavigator = Navigator & { getInstalledRelatedApps?: () => Promise<RelatedApp[]> };

/**
 * Asks a Chromium browser whether this app is installed on the device, through the manifest's
 * `related_applications` entry for itself. Chrome answers only on Android and from inside the
 * app's scope. Other browsers have no such check and answer "unsupported".
 */
export async function checkRelatedApps(nav: Navigator): Promise<Exclude<RelatedCheck, "checking">> {
  const related = nav as RelatedNavigator;
  if (typeof related.getInstalledRelatedApps !== "function") return "unsupported";
  try {
    const apps = await related.getInstalledRelatedApps();
    return apps.some((app) => app.platform === "webapp") ? "installed" : "missing";
  } catch {
    return "unsupported";
  }
}
