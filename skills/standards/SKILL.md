---
name: standards
description: How Grez Studios builds apps, with the default stack and the code, UI, and security rules. Use before writing app code in a repo with no AGENTS.md.
---

# Standards

Grez Studios' defaults for web apps. A repo's own `AGENTS.md` replaces them.

## Default stack

The new-project interview picks each project's stack from its use cases, with `../new-project/stacks.md`. These are the defaults it starts from.

- Next.js App Router, on bun.
- Convex for data and file storage.
- Better Auth for auth, Google as the initial provider, joined to Convex through the `@convex-dev/better-auth` component. It replaced Auth.js, which gets only security fixes since September 2025.
- Stripe for payments, server-side only, Connect for multi-party payouts.
- Resend for email.

## Rules

The rules live in `rules/`, one file per part, written for any contributor. `../sync-rules/SKILL.md` copies the parts a project uses into its `AGENTS.md`, word for word.

In a repo with no `AGENTS.md`, read every part that applies before writing code:

- `rules/quality.md`, `rules/code.md`, `rules/security.md`, `rules/git.md`, and `rules/writing.md`: every repo. `../audit/SKILL.md` scores an app against the quality bar.
- `rules/next.md`: a Next.js app.
- `rules/deploy.md`: an app deployed on Vercel. It says where checks, deploy steps, scheduled work, and backups run.
- `rules/authorization.md`: an app where people sign in and hold different access, through roles or custom policies, in the app or inside a shared record. `../convex/authorization.md` is its reference build in Convex.
- `rules/ui.md`: any UI. Copy `lint/ui-library.mjs` to the repo's `eslint/` folder and spread `uiLibrary()` in each app's eslint config. `headings/` is the reference build for headings that never split a word: copy `heading.tsx`, `word-width.ts`, and its test to the component library and `words-check.mjs` to the app's scripts, then replace the letter widths with the ones `words-check.mjs --measure` prints for the app's heading face.
- `rules/motion.md`: an app that animates as the page scrolls or reveals content as it scrolls into view. `motion/` is its reference build: copy `motion-tokens.ts`, `screen-lock.tsx`, `scroll-fx.ts`, and both tests to the component library, add `scroll-fx.css` to the theme CSS, render `ScreenLock` first in the root layout's body, and pass `motion: true` to `uiLibrary()`. Run `motion/phone-check.mjs` against a production build after a change to motion.
- `rules/install.md`: an app that offers to install itself on the home screen. `../install-banner/SKILL.md` is its reference build.
- `rules/rebuild.md`: a site that replaces a client's old site. `rebuild/` is its reference build: copy `site-origin.ts` and both tests to the app's `src/lib/`, and set the client's domain in `own-assets.test.ts`.
- `rules/prds.md` and `rules/convex.md` point at project docs. A repo without those docs uses `../prd/SKILL.md` and `../convex/SKILL.md` instead.
