import { captureScript } from "@/lib/install/prompt";

/**
 * Inline, so it runs while the page parses. Chromium can fire its install event before React
 * loads, and a listener added after hydration would miss it. Render once, in the root layout.
 */
export function InstallCapture() {
  return <script id="install-capture" dangerouslySetInnerHTML={{ __html: captureScript }} />;
}
