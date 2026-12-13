import type { MetadataRoute } from "next";
import { SITE_ORIGIN } from "@/lib/games";

export default function manifest(): MetadataRoute.Manifest {
  return {
    // The id keeps today's installs as the same app. It matches the start_url they were installed with.
    id: "/play",
    name: "Rumpus",
    short_name: "Rumpus",
    description: "Party games for the people you're stuck with. Phones out, one room code, everybody plays.",
    start_url: "/play",
    scope: "/",
    display: "standalone",
    background_color: "#15102E",
    theme_color: "#FFD23F",
    categories: ["games", "entertainment"],
    icons: [
      { src: "/icon.svg", sizes: "any", type: "image/svg+xml", purpose: "any" },
      { src: "/icons/icon-192.png", sizes: "192x192", type: "image/png", purpose: "any" },
      { src: "/icons/icon-512.png", sizes: "512x512", type: "image/png", purpose: "any" },
      { src: "/icons/maskable-512.png", sizes: "512x512", type: "image/png", purpose: "maskable" },
    ],
    // Lets Chrome on Android tell the install banner whether this app is already installed.
    related_applications: [{ platform: "webapp", url: `${SITE_ORIGIN}/manifest.webmanifest`, id: `${SITE_ORIGIN}/play` }],
    prefer_related_applications: false,
  };
}
