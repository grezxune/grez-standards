---
name: install-banner
description: The install banner pattern for web apps, with a reference build. Use when adding or changing an install banner, an add-to-home-screen prompt, or a web app manifest.
---

# Install banner

How to build the banner the `install` rules part asks for (`../standards/rules/install.md`). Read that part first: it is the contract, and this skill is the build.

`reference/` is a working build, copied from Rumpus (Next.js App Router, React 19, Tailwind, Vitest). Its folders mirror an app's, so each file lands at the same path in yours. The window keys and the storage key use the prefix `app`: change it to the app's own.

## The decision

`reference/src/lib/install/offer.ts` decides in one pure function. The first reason that applies wins, so the order is the design:

| Order | Hidden when | Reason |
|---|---|---|
| 1 | Rendering on the server | `server` |
| 2 | The page runs as the installed app | `standalone` |
| 3 | The browser's install dialog is open | `answering` |
| 4 | An in-app browser, such as Instagram's | `in-app-browser` |
| 5 | The browser reported an install, this browser remembers one, or Chrome finds the app installed | `installed` |
| 6 | Desktop | `desktop` |
| 7 | The route is not on the calm list | `busy-screen` |
| 8 | No moment of value yet | `not-engaged` |
| 9 | Three Not nows | `stopped` |
| 10 | Inside a snooze | `snoozed` |
| 11 | No prompt yet, and Chrome's installed check or the prompt's grace is still out | `checking` |

Past every reason, the banner shows. It offers **one tap** when the browser handed over its `beforeinstallprompt` event, and **steps** otherwise.

A browser that fires `beforeinstallprompt` often fires it a moment after load. `relatedState()` holds the banner hidden for `PROMPT_GRACE_MS` in those browsers before it settles on steps, so Show me how never turns into Install under the person's thumb. Open steps stay open if the prompt arrives while someone reads them.

## What each browser gets

Checked in December 2026. Recheck against https://web.dev/articles/install-criteria and Apple's iPhone User Guide when a major browser ships.

| Browser | How it installs | The banner offers |
|---|---|---|
| Chrome, Edge, Samsung Internet, Opera on Android | `beforeinstallprompt`, after a tap and 30 seconds on the site | One tap. Steps when no event came and `getInstalledRelatedApps()` finds no installed copy |
| Firefox on Android | Menu, then Install. No event | Steps |
| Safari on iOS and iPadOS 26 | Share sheet, then Add to Home Screen. Every site added there opens as a web app, through an Open as Web App switch that starts on | Steps |
| Chrome, Edge, Firefox on iOS | Their Share menu, since iOS 16.4 | Steps |
| In-app browsers | None | Nothing |
| Chrome and Edge on desktop | `navigator.install()` from Chrome 158, or `beforeinstallprompt` | Nothing, unless the app opts in to one tap |
| Safari on macOS, Firefox on desktop | File, then Add to Dock. Firefox on Windows pins to the taskbar | Nothing |

No browser needs a service worker to install. No iOS browser can say whether the app is installed, and the installed app keeps storage apart from Safari, so on iOS the back-off does the work.

Known gaps: an iOS app that opens links in Safari's in-app view sends Safari's user agent, so the banner shows steps that view cannot follow. Threads is not on the in-app list yet. An Android tablet that asks for desktop sites reads as desktop and gets no offer.

## Build it

1. **Manifest and icons.** Write `src/app/manifest.ts` from `reference/src/app/manifest.ts`. Keep `id` equal to the `start_url` the app already shipped, or today's installs become a second app. Make PNGs from the app's mark with `rsvg-convert`: `icon-192.png` and `icon-512.png` on a clear background, `maskable-512.png` with the mark inside the center 80% on the brand's background, and `src/app/apple-icon.png` at 180 by 180, opaque and full bleed, since iOS rounds the corners and paints clear pixels black. Check `.gitignore` keeps them. Done when `/manifest.webmanifest` lists every icon, each icon answers 200, and the page head has `<link rel="apple-touch-icon">`.
2. **Library pieces.** The banner needs three components in the app's library. Restyle each one with the app's tokens, keeping its behavior:
   - `FloatingBanner`, from `reference/src/components/ui/floating-banner.tsx`. Fixed to the bottom inside the safe areas, below dialogs and above sticky bars. It takes no focus. Escape inside it closes it. The card it is animating out is `inert`, so a double tap lands once. While it shows it sets `--floating-banner-clearance` on the root.
   - Every library piece that reads the variable: the shell's main column adds it to its bottom padding, so the last row stays clear, and each piece pinned to the bottom adds it to its bottom offset, such as `bottom-[max(1rem,calc(var(--floating-banner-clearance,0px)+0.5rem),env(safe-area-inset-bottom))]` on a sticky action bar or a back-to-top button. Done when no bottom-pinned piece on a calm route hides under the banner.
   - `InlineIcon`, a button's icon inside a sentence, drawn as a small key, with a label for screen readers.
   - A numbered list for the steps.

   `placement="inline"` draws the banner in place. Demo every state on `/dev/ui` with it: one tap, iOS steps, Android steps, and a button that floats it for real.
3. **The logic.** Copy `src/lib/install/` and `src/hooks/use-install-offer.ts`. Rename the `app` prefix in `prompt.ts` and `memory.ts`.
4. **The capture.** Render `InstallCapture` as the first child of `<body>` in the root layout. It must be an inline script: the event can fire before React loads. With a nonce-based CSP, pass the nonce to the script.
5. **Mount and moment.** Render `InstallBanner` once inside the providers, inside any provider its buttons need. List the calm routes in `calm.ts`: screens a returning person browses, never sign-in, checkout, onboarding, a form, or a live session. Call `markInstallMoment()` where the person first gets value, such as a game starting or a first save. Done when one call site marks the moment and every listed route is calm.
6. **Copy.** The title says what happens: "Put {App} on your home screen". The description gives one concrete reason in the app's voice. The buttons are Not now, then Install or Show me how, and Done once the steps show. Keep the steps' wording from `install-steps.tsx`, since it names the buttons each browser shows.
7. **Tests.** Copy `tests/install/` and change the calm routes in `offer.test.ts` to the app's. Done when the suite covers every reason in the decision table, each user agent in `device.test.ts`, and the back-off.

## Verify in the browser

Open a calm route in the browser pane with the mobile preset, which sends an Android Chrome user agent, then:

1. With empty storage, no banner shows.
2. Run this, then reload. After the prompt's grace, about four seconds, the banner shows with Show me how:

   ```js
   localStorage.setItem("app:install", JSON.stringify({ engagedAt: Date.now() - 60000, notNow: 0, hiddenUntil: null, installedAt: null }));
   ```

3. Show me how lists the Android steps. Done hides the banner and stores a 90-day `hiddenUntil`, and the main column's bottom padding drops back.
4. Set the step 2 value again, reload, and hand the page a stand-in for Chrome's event. The button turns to Install, and tapping it twice calls `prompt()` once:

   ```js
   const e = new Event("beforeinstallprompt", { cancelable: true });
   e.prompt = () => Promise.resolve();
   e.userChoice = Promise.resolve({ outcome: "dismissed", platform: "web" });
   dispatchEvent(e);
   ```

5. A double tap on Not now stores one strike, not two.
6. On a calm route with a sticky bottom bar, the bar sits above the banner.
7. A route off the calm list, and both themes, look right.

## When people sign in across browsers

On iOS the browser cannot tell that the app is installed. An app where people keep one account in the browser and the installed app can close that gap on the server: the installed app reports an open, at most daily, for the signed-in account and platform, and the banner stays hidden when that account opened the installed app on this platform in the last 60 days. Sizably does this with `users:recordAppOpen` and `users:getAppOpens`. Skip it for guest accounts, since each storage gets its own guest.

## An offline page

Installing needs no service worker. An app that wants an offline page in the installed app adds one that answers only failed page loads with a static page, caches nothing else, and is served with `Cache-Control: no-cache`. Sizably's `public/sw.js` is one.

## Done when

- `../audit/conform.sh --parts install <repo>` passes every `install.*` check.
- The project's `check` script passes.
- Each step under "Verify in the browser" behaves as written.
- `/dev/ui` demos the banner's states.
