# Changelog

## Unreleased

- The `new-project` skill makes the repo with `grez-new`, the command of the `grez-starter` kit, when the approved stack fits it: Next.js on Vercel, Convex or no database, and Better Auth or no sign-in. It maps the interview's answers to the kit's modules, runs without prompts, and says which files the kit made and which still need writing. Any other stack is still set up by hand.
- The skill files each new repo in Grez Hub, as the kit's README says.
- The skill sets up the repo before it writes `docs/stack.md` and the PRD, since the kit needs an empty folder. The interview also asks about an old site's domain, where contact messages go, and scroll motion.
- The stack guide lists Grez CMS as the runner-up to Sanity.
- `phone-check.mjs` measures the page by its body. The `<html>` element is always at least as tall as the window, so a page shorter than the window failed the address bar check every time.

## 2.9.0 (2026-12-29)

Placeholder text stays readable. A check of every app found eight with placeholders under 4.5:1, most of them a muted color faded to 70% or less.

- The `ui` part sets the placeholder color once, on the shared field class, to the muted text token at full strength. It holds 4.5:1 on the field in both themes.
- `ui-library.mjs` fails a faded placeholder class, such as `placeholder:text-muted/70`, in every file, the library included.

On its next visit, an app with the part moves any faded placeholder to a solid token and measures it against the field in both themes.

## 2.8.0 (2026-12-25)

Headings keep their words whole. On a client site, a page title sized from the window sat in a narrow column, and the page let any word break, so "Diagnostics" ended with its last letter alone on a second line. The same thing happened on three pages, at widths nobody had opened.

- The `ui` part sends every heading and every other line of display type through one library component. It sizes the type to its own column, so the longest word fits on one line.
- `skills/standards/headings/` holds the reference build: `heading.tsx`, `word-width.ts` with its test, and `words-check.mjs`. The check opens every page at 12 widths and fails on a split word or a heading that leaves its box. `--measure` prints the letter widths of the app's own heading face.
- `conform.sh` warns when a project with the part has no `word-width.test.ts`.

On its next visit, an app with the part copies the reference build, puts in its own face's letter widths, moves its headings onto the component, and runs the check.

## 2.7.0 (2026-12-18)

Access now comes from policies. A role is a built-in policy, a named set of permissions, and an app can add custom policies and one person's changes when owners need them. An app that gives each member one role still conforms and keeps its data as it is.

- The `authorization` part defines a policy as a named set of permissions. The catalog defines the built-in policies, which are the roles, and marks each permission grantable or owner-only. Role names still appear only in the catalog.
- A grant gives one person one policy in one scope. A person can hold several grants. A grant can be limited to chosen records and can end at a set time. Access is the union of a person's active grants, and there are no deny rules. A role on the membership row counts as that member's one grant.
- An owner can build custom policies, stored as data, from grantable permissions. Owner-only permissions stay in the built-in Owner policy.
- A custom policy can build on a base: a built-in policy other than Owner, or another custom policy. It then stores only additions and removals, so later additions to the base reach everyone on it, unless the policy removed them. A custom policy with no base is a plain list. A base is set when a policy is made and never changes, so bases can't loop, and a chain is at most two based custom policies deep, plus a personal policy on top. The editor shows how many people a change reaches, through every policy built on it.
- Turning one permission on or off for one person moves them to a personal policy. It stores only what was added and removed against the policy they held, so later additions to that base still reach them. The screen shows the base's name with "customized", and reset clears the differences in one step. With no differences left, the person holds the base again. An owner can save a personal policy as a custom one. It keeps the same base and differences, and the person moves onto it. People on the Owner policy can't be customized.
- One access-change function replaces the role-change function. It handles grants, custom policies, personal edits, invites, and suspending a member. It refuses a change to your own grants, giving or taking a permission you don't hold, wider reach than yours, an owner-only permission in a custom or personal policy, and a scope left with no owner. It compares permissions instead of role ranks. An app with one built-in policy per member, where each holds every permission of the one below it, may keep its rank compare.
- In a scope with two or more owners, adding or removing an owner waits for a second owner to confirm. Inviting an owner counts as adding one, and suspending one counts as removing one. An Owner grant has no record limits and no end.
- The test matrix covers each built-in policy, and once the app has them, a custom policy, a personal policy, a record-limited grant, and an ended grant. Base tests show that a base addition reaches people on a personal policy and on a saved custom policy, and that a removal stored on either survives. A property test shows that no sequence of access changes gives anyone a permission their granter lacked.
- `skills/convex/authorization.md` starts with the one-role-per-member setup, then adds the `policies`, `grants`, and `grantRecords` tables, custom and personal policies resolved against their base within a depth limit, record limits and end times in `authorize`, and the second-owner confirmation. `authorize` now checks the record's workspace itself, and refusals from the access-change function are logged like any other.
- The audit's security rubric, the convex skill, and the new-project interview follow the new model.

An app with the part keeps its schema. On its next visit it adds what it lacks:

- the grantable or owner-only mark on each permission in its catalog
- invites and suspending a member through the access-change function, and the refusal to take away a permission the actor doesn't hold
- the second-owner confirmation for adding, inviting, suspending, or removing an owner
- the property test

## 2.6.0 (2026-12-18)

A new `motion` part for apps that animate as the page scrolls. On a client site, effects that looked smooth on a desktop trailed the thumb on an Android phone, the hero photo zoomed when the address bar hid, a stacked list of photo panels left a whole screen blank while it waited to reveal, and on a phone set to reduce motion every photo stayed hidden. Only an app with scroll motion needs the part. Add it with `grez sync . --add-part motion`, then copy the reference build.

- The `motion` part makes every scroll-linked effect a CSS scroll-driven animation, which the browser runs on the compositor. A script reads the scroll only to flip a state, such as hiding the header.
- Timed animations move `transform`, `opacity`, and `clip-path`. With motion, they pass a `transform` string through `useMove()`, since motion runs its `x`, `y`, `scale`, and `rotate` keys on the main thread. Elements draw with `m` inside `LazyMotion`, and first-screen entrances are CSS keyframes.
- A reveal starts once its element's top edge is a tenth of the window into view, whatever the element's height, through one shared `VIEW`. Each item of a list that stacks on phones watches the viewport itself, `rowStagger()` delays only items in one row, and curtains over large areas ease out.
- Under reduced motion nothing travels, and the first frame matches the server's. A component reads `useReducedMotion()` only for transitions, or for an `animate` that shows the element at once, because React keeps the server's styles when it hydrates.
- Nothing in the page's flow is sized from `svh`, `dvh`, or `vh`. `ScreenLock` pins `--screen` in pixels on touch screens. The header keeps one height, hides only after a steady scroll, and skips its blur on touch screens.
- `skills/standards/motion/` holds the reference build: `motion-tokens.ts`, `screen-lock.tsx`, `scroll-fx.ts` and `scroll-fx.css`, `reveals.test.ts`, `scroll-fx.test.ts`, `reduced-motion.test.ts`, and `phone-check.mjs`. The phone check touch-scrolls each page on a slowed Android phone, with reduced motion off and then on, and fails on repeated script writes, long frames, layout shift, screens left blank after a swipe, reveals that never finish, and resizes when the address bar hides. It also reloads each page halfway down.
- `uiLibrary()` takes `motion: true`, which refuses `motion`, `useTransform`, and motion's positional keys in every file, the library included.
- `conform.sh` checks a project with the part for the lint option, `useTransform`, reveals that wait for a share of their element, window units, the screen lock, and the three tests. The audit's performance rubric reads those checks and the phone check.

## 2.5.0 (2026-12-17)

Every pull request now bumps the app's version, so each build an app ships says which one it is. Before this, the `git` part asked for a changelog entry only for meaningful changes, and apps kept one version across many changes.

- The `git` part asks every pull request to bump the version by semantic versioning: major for a change that breaks saved data, an API, or a promise users rely on, minor for a new feature or a change in what the app does, and patch for everything else. Before 1.0.0, a breaking change bumps the minor version.
- The repo has one version, in the root `package.json`, or in a monorepo, in the main app's `package.json`.
- `CHANGELOG.md` gets a heading for each version, such as `## 1.4.0 (2026-12-17)`, and its top heading names the current version. A repo with a `## Unreleased` section moves those entries under the version its next pull request bumps to.
- `conform.sh` checks that the top heading of `CHANGELOG.md` names the version in `package.json`, as `git.version`.
- A new project starts at `0.1.0` with a changelog heading for its setup. A visit's rules update is logged under the version that pull request bumps to.
- "Update `CHANGELOG.md` for meaningful changes" is retired.

## 2.4.0 (2026-12-17)

A new `rebuild` part for sites that replace a client's old site. A rebuild's link preview showed the old site, because its share image pointed at the client's domain, which still served the old site. Only a repo that rebuilds a client's site needs the part. Add it with `grez sync . --add-part rebuild`, then copy the reference build.

- The `rebuild` part keeps a rebuild from showing, loading, linking to, or pointing share tags at the old site. Every image, font, video, and file is downloaded into the repo and served by the app, and nothing loads from the old site's builder hosts, such as `wixstatic.com`, or from any other host.
- Every absolute URL, from `metadataBase` and `og:image` to the sitemap and structured data, starts with `SITE_ORIGIN`: `https://` plus `VERCEL_PROJECT_PRODUCTION_URL` on Vercel, and localhost elsewhere. No source file holds a URL on the client's domain while it points at the old site.
- The client's domain joins the Vercel project in the same step that moves its DNS. Vercel's production URL is the project's shortest production domain, so a domain added early would become `SITE_ORIGIN` while it still serves the old site.
- The CSP keeps `img-src` to `'self' data: blob:`, `font-src` to `'self' data:`, and `media-src` to `'self'`.
- `own-assets.test.ts` fails the build on the old site's hosts and on content loaded from another host. `skills/standards/rebuild/` holds it, `site-origin.ts`, and `site-origin.test.ts` as the reference build.
- `conform.sh` checks a project with the part for builder hosts in its source, a fixed `metadataBase`, a missing `own-assets.test.ts`, and a CSP that lets images, fonts, or media load from another host. The audit's design rubric reads those checks.

## 2.3.0 (2026-12-15)

Four lessons from reviewing pull requests that contributors built by directing an agent in plain words. Each one showed up in more than one pull request, or once with a high cost. No project needs code changes for this version.

- The `code` part asks for the code that already does part of the job before any new code. A request that redoes that work, or reverses a decision a PRD or test records, gets named and a smaller path proposed first. A contributor who is not an engineer counts on the builder for that judgment.
- The `code` part asks tests to cover the edges of a change: both ends of a date range, a blank or missing value, and records an older version saved.
- The `writing` part treats docs, help pages, consent text, UI copy, PRDs, code comments, and pull request descriptions as promises. A change updates every promise it makes false, in the same pull request.
- The `security` part keeps security tests and a PRD's "never" lines as the owner's decisions. Changing one takes its own pull request. A change that deletes or overwrites someone's work keeps a way back, and a one-time clear of production data starts with a backup.

The `grez` command and the visit steps changed after 2.2.0 too:

- A new rules version reaches a project on its next visit, not through a pull request in every project. Merging a version bump starts no builds.
- `grez here` checks the repo that holds the current folder before an agent's first change. It fast-forwards this machine's grez-standards when it sits clean on `main`, at most one fetch an hour, then says when the repo's branch is behind its upstream or its block is behind the current rules. `--hook` prints nothing when there is nothing to do, for a session hook.
- `grez changes <version>` prints the changelog entries of every version after the one a repo has.
- The sync-rules skill's "Update a repo on a visit" lists the steps: pull, `grez sync .`, delete retired rules, apply each listed change, audit, and record the update in the repo's changelog. `grez sync --all --pr` is for a rollout someone asks for.

## 2.2.0 (2026-12-13)

- The `deploy` part limits the no-workflows rule to private repos. An account's Actions minutes are one monthly pool, and GitHub stops every job when it runs out. A public repo may also run its checks in GitHub Actions, where standard runners are free, and its Vercel build still runs them. `deploy.no-workflows` now warns instead of failing, because `conform.sh` can't tell a public repo from a private one.
- The `deploy` part says a skipped build skips its checks. A project that skips builds still builds when a file its checks read changes. An Ignored Build Step compares `HEAD` with `VERCEL_GIT_PREVIOUS_SHA` and builds when that commit is missing, since `HEAD^` reads only the last commit of a push. `deploy.ignore-step` fails an `ignoreCommand` in `vercel.json` that compares with `HEAD^`.
- The build runs unit and integration tests. End-to-end browser tests run locally or against the preview deployment.
- The clean environment for checks can come from `env -i` in a shell script or a list of passed variables in a Node script. `deploy.build-checks` accepts both, follows `import` paths from the file that names them, and reads up to 20 script files. A `pipefail` bug made it miss tests in long scripts.
- The audit's infrastructure rubric checks the Ignored Build Step.

## 2.1.0 (2026-12-13)

- The `deploy` part moves checks from each developer's machine into the Vercel build. `build:vercel` starts with lint, typecheck, and tests, and a failed check fails the build before anything deploys. The checks run under `env -i` with only `PATH`, `HOME`, `TMPDIR`, `CI=1`, and `NODE_ENV=test`, so tests never see the build's secrets. In a monorepo, each app's build checks that app and the shared packages. The `check` script stays as the same checks run locally.
- The `deploy` part says a repo has no GitHub Actions workflows. Each job a workflow would run goes to the Vercel build, Convex or Vercel Cron, or a Convex scheduled function. A deploy to a second host runs in `build:vercel`, with its secrets in the Vercel project's environment.
- `conform.sh` checks both: `deploy.no-workflows` fails on any workflow file in `.github/workflows/`, and `deploy.build-checks` fails when `build:vercel`, or a script it runs up to three levels down, has no `env -i` run of lint, typecheck, and tests. The audit's infrastructure rubric reads them, and `setup-hosting` sets up the build that way.
- The README opens with a banner in the Grez Studios look: the current GS mark on its wash, the wordmark, and the title STANDARDS.

## 2.0.0 (2026-12-12)

The standards moved out of ai-tools into this repo, grez-standards, with their history. ai-tools keeps the rules for how agents behave. This repo holds how Grez Studios builds apps: the default stack, the shared rules every project carries, and the skills and command that keep them current. Entries before 2.0.0 come from ai-tools and include changes to files that stayed there.

- The block's marker is `grez-standards`: `<!-- BEGIN:grez-standards v2.0.0 <parts> -->` and `<!-- END:grez-standards -->`. `sync.sh` reads a block with the old `ai-tools-rules` marker and writes the new marker in its place. `conform.sh`, `collect.sh`, and the command read both.
- The block's header, the lint file, and the `quality` and `install` parts link to this repo.
- The `ai-tools` command is now `grez`. Its registry lives in `~/.config/grez`, or `$GREZ_CONFIG_DIR`.
- `scripts/install.sh` links each skill into `~/.claude/skills` and `~/.agents/skills` one folder at a time, so skills from other repos and tools sit beside them, and links `bin/grez` into `~/.local/bin`.
- The `deploy` part offers to move a new domain's DNS to Vercel, a rule that sat in the global agent rules before. It turns on the Vercel DNS zone before the nameservers switch.
- The audit's JavaScript budget depends on the kind of page. An app page gets 365 kB and counts as high past 650 kB. A content page keeps 200 kB and counts as high past 365 kB. The numbers follow the 75th-percentile baseline in "The Performance Inequality Gap, 2024". The old 200 kB budget for every route failed every signed-in page of a Next.js app with React and Convex, which start near 160 kB before their own code.

## 1.1.0 (2026-12-12)

- The `install` part sets one pattern for apps that offer to install themselves on the home screen. One banner, mounted once, floats at the bottom without taking focus. While it shows, the page grows a bottom clearance and bottom-pinned pieces rise above it. It waits for a moment of value and a calm route. Chromium browsers install in one tap through a `beforeinstallprompt` event that an inline script keeps from the first paint, and every other browser gets numbered steps. It stays hidden inside the installed app, in in-app browsers, on desktop, and once the browser reports an install. Not now hides it for 30 days, Done after the steps for 90, a double tap counts once, and the third one stops it for good. The manifest carries an `id`, PNG and maskable icons, and a `related_applications` entry, and iOS gets an `apple-icon.png`.
- The `install-banner` skill is the part's reference build, copied from Rumpus: a pure decision function with a named reason for each way the banner hides, the platform table as of December 2026, the library pieces, tests, and the steps to verify it in a browser.
- `conform.sh` checks a project with the `install` part for a complete manifest, an iOS icon, a captured install event, one listener per app, and a standalone check. The audit's design rubric reads those checks.

## 1.0.0 (2026-12-11)

The first numbered version of the shared rules. Blocks synced before it read as unversioned.

- The `authorization` part sets one pattern for apps where people hold roles. Code checks a named permission from one catalog, never a role. One helper reads the caller from the session, and public functions take no caller id. Every public function goes through gateway builders that declare the action it needs, and records are checked by `.all`, `.own`, and `.assigned` scope, with a refused record reading as not found. One function changes roles, with a last-owner guard and an audit row. Tokens narrow a person's permissions, and a matrix test calls every public function as each role. `skills/convex/authorization.md` is the reference build, the `convex` skill drops caller-id arguments for it, and the audit's security rubric checks it.
- `VERSION` numbers the shared rules. `sync.sh` writes it into each block's marker and header, so every project shows which rules it has.
- `bin/ai-tools` keeps every project current. It tracks projects in a registry outside this repo (`discover`, `add`, `remove`), shows each one's version on its default branch and its open sync pull request (`status`), syncs projects through pull requests from a temporary worktree without touching their checkouts (`sync --pr`), and checks each one against the rules it carries (`audit`, with `--deep` for the full audit skill). `scripts/install.sh` links it into `~/.local/bin`.
- `skills/audit/conform.sh` checks a project against each rule it carries, statically, in seconds. `collect.sh` saves its output as `conform.txt` for the rubrics.

### Before numbered versions

- `sync.sh` reads a folder that only groups projects, such as `clients/jacoby`, as the projects inside it, and `--check` skips loose files. So `sync.sh --check ~/code/grez-studios/*/*`, the README's example now, reaches every repo in the sorted code folder.
- The global rules clean up after a merge: delete the branch on origin and locally, and remove its worktree with `git worktree remove`. Git keeps a worktree that has uncommitted work, and the agent reports it.
- The README banner shows the current Grez Studios logo: the GS mark on its watercolor wash, the drawn wordmark, and the brand's Night, Lagoon, Chakra Petch, and Bai Jamjuree.
- The global rules send every AWS change through `aws-kit`. AWS's own skills and MCP server are for docs and reading.
- Skills that other tools install through the `~/.claude/skills` link, such as the AWS Agent Toolkit's and the Sentry CLI's, stay out of the repo through `.gitignore`. One pattern covers every `aws-*` folder except `aws-kit`, so new toolkit skills stay out too.
- The global rules say `/dev/ui` is each component's spec, and that every app ships a light and a dark theme that follows the device's setting until the user picks one.
- `new-project` starts with an interview about what the app does: its roles, use cases, data, surfaces, and constraints. It then recommends a stack and layout for that app from `stacks.md`, which says when Postgres on Supabase beats the Convex default, which costs to design for with each, and which apps a monorepo holds. The approved choices go in the project's `docs/stack.md` with their reasons, and the interview becomes the first draft PRD.
- The `deploy` part says where work runs that a CI pipeline or a scheduled workflow would do: checks in the project's `check` script before each push, deploy steps in the Vercel build (Convex first, failing the build when it can't), scheduled work in Convex crons or Vercel Cron, background work in Convex scheduled functions or `after()`, and backups in the database host's scheduled backups. The global rules point at it, `setup-hosting` sets the build command from it, and the audit checks it.
- Every app holds a quality bar: 9 or higher out of 10 in security, reliability, performance, infrastructure, maintainability, and design. `quality.md` scores each area by its worst open finding and says when an agent fixes a gap and when it asks. The sync carries it into every project as the `quality` part, the global rules point at it, and each PRD gets a Quality section.
- `audit` scores an app against the quality bar with evidence for every finding, writes a dated report to `audits/`, and resolves every area below 9. `collect.sh` runs the mechanical checks, and one rubric per area lists the rest.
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
