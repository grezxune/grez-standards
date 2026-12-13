/**
 * Screens calm enough to offer the app on: places a returning player browses between games. Every
 * other screen stays clear, from sign-in and hosting setup to the lobby and a live game, so a new
 * route gets no offer until someone adds it here.
 */
const CALM_EXACT = ["/play"];
const CALM_UNDER = ["/games", "/decks", "/history"];

export function isCalmPath(pathname: string): boolean {
  if (CALM_EXACT.includes(pathname)) return true;
  return CALM_UNDER.some((root) => pathname === root || pathname.startsWith(`${root}/`));
}
