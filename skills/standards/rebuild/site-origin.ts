/*
 * The origin that serves this app. Every absolute URL the pages send out
 * (metadataBase, canonical links, share images, the sitemap, robots.txt, and
 * structured data) starts with it.
 *
 * Copy to the app's src/lib/. Never hard-code the client's domain here while it
 * still points at the old site: a URL built from it sends visitors, crawlers,
 * and link previews to the old site. Once the domain points at this project,
 * Vercel reports it as the production domain, and every URL follows on the
 * next build.
 */
export function siteOrigin(
  env: Record<string, string | undefined> = process.env,
): string {
  // Vercel sets this at build and run time, in previews too, to the project's
  // shortest production domain, without a scheme.
  const host = env.VERCEL_PROJECT_PRODUCTION_URL?.trim();
  if (host) return `https://${host.replace(/^https?:\/\//, "").replace(/\/+$/, "")}`;
  return `http://localhost:${env.PORT?.trim() || "3000"}`;
}

export const SITE_ORIGIN = siteOrigin();
