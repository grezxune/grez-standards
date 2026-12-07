# Changelog

## Unreleased

- `sync-rules` copies the shared rules into a marked block of a project's `AGENTS.md` with `sync.sh`, word for word. A later run rewrites only that block, `--check` lists repos whose block is behind, and `retired.md` lists rules that left the shared set so a sync deletes their old copies.
- `standards` keeps its rules as part files in `skills/standards/rules/`, written for any contributor, so one source feeds every project. The UI part covers monorepos, where shared components live in `packages/ui`, and carries `/dev/ui` as each component's spec and the System, Light, and Dark theme control.
- The `ui` part ships its lint rule, `skills/standards/lint/ui-library.mjs`. Outside the component library it fails `className`, `style`, and `*ClassName` props, `<style>` tags, color values, class helpers, CSS imports, and browser dialogs. `sync.sh` copies it into every repo with the `ui` part, and `--check` names each app whose lint config doesn't import it and call `uiLibrary()`.
- `new-project` writes the project's own sections and adds the shared block through `sync-rules`, in place of a condensed copy the project kept by hand.
- The shared rules no longer set a 200-line target per file. This repo's own `AGENTS.md` no longer forbids AI attribution in commits and PRs, which the global rules stopped forbidding on 2026-10-18.
- `aws-kit` skill, vendored from the public aws-kit repo. Agents use it to create AWS accounts and deploy any AWS resource for a project through the aws-kit CLI.
- `standards` keeps sticky sidebars and headers in place: the window scrolls the page, `body` clips with `overflow-x: clip` instead of `hidden`, and every other rule in `globals.css` sits in a Tailwind layer. `new-project` checks that `/dev/ui` keeps its sidebar and header when scrolled.
- The global rules offer to move a new domain's nameservers to Vercel, so its DNS is managed through the Vercel API. It is an offer, never a requirement. `setup-hosting` makes the same offer before falling back to A and CNAME records.
- `standards` recommends Better Auth instead of Auth.js, which gets only security fixes since September 2025. `setup-hosting` says which Better Auth variables go in Convex and which in Vercel, and the Google callback address.
- `convex` sets up auth through the `@convex-dev/better-auth` component. Better Auth's tables live in the component, a trigger links each Better Auth user to a row in the app's `users` table by `authId`, and `getAuthUser()` checks the session itself, not only its token. The `getGoals` example now checks who is asking.
- Every app's UI is built from its own component library. Styles live only in `src/components/ui/`, lint keeps them out of screens, and `/dev/ui` shows every component. The global rules say so in one line, `standards` has the full setup, `new-project` creates it, and `design-plan` points at the gallery.
- First public version: the global rules file, eleven skills, and the install and update scripts.
