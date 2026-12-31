![Grez Studios standards: how Grez Studios builds apps](assets/banner.png)

# grez-standards

How Grez Studios builds apps. This repo holds the default stack, the rules every project carries in its own `AGENTS.md`, and the skills and command that put those rules in each repo and keep them current.

The rules are written for any contributor. A developer reads them in the repo, and so does any coding agent, such as Claude Code or Codex, with nothing installed. The skills are how an agent applies them: an interview that picks a new project's stack, a PRD template, an audit against the quality bar.

How agents behave on one person's machine lives in a separate repo, [ai-tools](https://github.com/grezxune/ai-tools). Nothing here depends on it.

## Default stack

[`new-project`](skills/new-project/SKILL.md) picks each project's stack from its use cases, with [`stacks.md`](skills/new-project/stacks.md). These are the defaults it starts from:

- Next.js App Router, on bun.
- Convex for data and file storage. Postgres on Supabase when the app needs SQL, heavy reports, or database-enforced rules.
- Better Auth, with Google as the first provider.
- Stripe for payments, server-side only, with Connect for payouts to more than one party.
- Resend for email.
- Vercel for hosting, preview deployments, and cron.

## Each repo carries its own rules

A teammate, a client, or a cloud session with none of this installed still follows the rules, because they sit in the repo's own `AGENTS.md`.

```
your-app/
├── AGENTS.md          the project's own notes, then the shared rules block
├── CLAUDE.md          one line: @AGENTS.md
├── DESIGN.md          the design plan, 80 lines at most
├── design/            assets, references, mockups, decisions.md
├── prds/README.md     the PRD template
├── docs/convex.md     Convex patterns, when the project uses Convex
└── CHANGELOG.md
```

The shared rules are part files in [`skills/standards/rules/`](skills/standards/rules). [`sync-rules`](skills/sync-rules/SKILL.md) copies the parts a project uses into a marked block of its `AGENTS.md`, word for word:

```bash
skills/sync-rules/sync.sh --parts "quality code security git writing next ui deploy prds" ~/code/your-app
skills/sync-rules/sync.sh ~/code/your-app            # later runs read the parts from the block
skills/sync-rules/sync.sh --check ~/code/your-app    # lists what is missing or stale, writes nothing
```

| Part | Goes in |
|---|---|
| `quality`, `code`, `security`, `git`, `writing` | Every repo |
| `next` | A repo with a Next.js app |
| `ui` | A repo with UI. Brings the lint file too. |
| `motion` | An app that animates as the page scrolls. Turns on the lint file's motion limits. |
| `install` | An app that offers to install itself on the home screen |
| `rebuild` | A site that replaces a client's old site |
| `authorization` | An app where people hold different access |
| `deploy` | A repo that deploys to Vercel |
| `prds` | A repo with `prds/` |
| `convex` | A repo that uses Convex and has `docs/convex.md` |

The block's marker carries the rules version from [`VERSION`](VERSION), such as `<!-- BEGIN:grez-standards v2.0.0 quality code ... -->`, so every project shows which rules it has. A run rewrites only the block, so a rule changed here reaches every repo on its next sync, and the project's own rules outside the block stay as they are. A project rule wins over a block rule. When a rule leaves the shared set, [`retired.md`](skills/sync-rules/retired.md) lists it, so the sync deletes old copies that predate the block. Blocks synced before 2.0.0 carry the old `ai-tools-rules` marker, and the next sync replaces it.

A project with the `ui` part also gets [`ui-library.mjs`](skills/standards/lint/ui-library.mjs), copied to its `eslint/` folder. Each app's `eslint.config.mjs` spreads `uiLibrary()` from it, so lint fails any screen that styles itself instead of composing the component library. `--check` names every app whose lint doesn't use it.

### Keeping every repo current

A new rules version reaches a project the next time someone works in it. Merging a version bump opens no pull requests and starts no builds. The `grez` command keeps a registry of every project that carries the rules, in `~/.config/grez`, outside this repo, and shows which ones are behind:

```bash
grez discover ~/code --add     # track every repo with the block, here or on a sync branch
grez status --behind           # each project still waiting for its next visit
grez here                      # before the first change in a repo: is it behind?
grez audit --all               # check each project against the rules it carries
```

`grez here` checks the repo that holds the current folder. It first fast-forwards this machine's grez-standards checkout when it sits clean on `main`, fetching at most once an hour. Then it says when the repo's branch is behind its upstream, or when the repo's block is older than the current rules. The sync-rules skill's "Update a repo on a visit" has the steps an agent takes next, in the branch it works on: sync the block, apply what `grez changes <version>` lists, and run the audit.

`grez here --hook` prints nothing when there is nothing to do, so a session hook can run it in the folder each session starts in. In Claude Code's `~/.claude/settings.json`, or Codex's `~/.codex/hooks.json`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup",
        "hooks": [{ "type": "command", "command": "\"$HOME/.local/bin/grez\" here --hook || true", "timeout": 20 }]
      }
    ]
  }
}
```

To roll a version out now instead, `grez sync --all --pr` opens a pull request, and so a build, in every project. `sync --pr` never touches a project's checkout. It works in a temporary worktree off the remote, commits to the open sync pull request's branch or a new `feature/shared-rules`, pushes, and opens the pull request when none is open, then removes the worktree. `audit` runs [`conform.sh`](skills/audit/conform.sh), the static check of each rule a project carries, in seconds per repo. `audit --deep` also runs the full audit skill through Claude Code, read-only, and saves its report outside the repo.

### Authorization

Apps where people hold different access carry the `authorization` part. Code checks a named permission from one catalog, never a role. A role is a built-in policy, a named set of permissions. An app can add custom policies that owners build, and personal policies that hold one person's changes to their base policy. Both can build on a base and stay linked to it, so later additions to the base reach everyone on them. Access is the union of a person's grants, and one guarded function changes it. Every public function goes through gateway builders that declare the action it needs, and a matrix test calls every function as each built-in policy. [`skills/convex/authorization.md`](skills/convex/authorization.md) is the reference build in Convex.

### Motion

Apps that animate as the page scrolls carry the `motion` part, so motion follows a touch scroll exactly and never leaves a phone's screen blank. Scroll-linked effects are CSS scroll-driven animations, timed animations move `transform` and `opacity`, reveals start a tenth of the window into view whatever the element's height, and nothing in the page's flow is sized from `svh`, `dvh`, or `vh`. [`skills/standards/motion/`](skills/standards/motion) is the reference build. `uiLibrary({ motion: true })` refuses main-thread motion, `conform.sh` checks the lint, the reveal trigger, the window units, the screen lock, and the tests, and [`phone-check.mjs`](skills/standards/motion/phone-check.mjs) touch-scrolls each page on a slowed phone and fails on what makes motion feel broken there.

### Install banner

Apps that offer to install themselves on the home screen carry the `install` part. It sets when the banner shows, how it backs off, and what the manifest holds, so every app asks the same way. The [`install-banner`](skills/install-banner/SKILL.md) skill is the reference build, and `conform.sh` checks the manifest, the iOS icon, and the captured install event.

### Site rebuilds

Sites that replace a client's old site carry the `rebuild` part. Until the client's domain moves to the new app, it still serves the old site, so the app never loads, links to, or shares a URL on it. Every asset lives in the repo, every absolute URL starts with the domain that serves the app, and a source test fails the build on the old site's hosts. [`skills/standards/rebuild/`](skills/standards/rebuild) is the reference build, and `conform.sh` checks the hosts, the origin, the test, and the CSP.

### The quality bar

Every app scores 9 or higher out of 10 in six areas: security, reliability, performance, infrastructure, maintainability, and design. [`quality.md`](skills/standards/rules/quality.md) defines the scores, and the sync puts it in every project's block, so every agent in the repo holds the bar on each change and each PRD.

- An area's score comes from its worst open finding, so 9 means nothing worse than low is open. Two audits of the same commit give the same score.
- The overall score is the lowest area, never an average.
- A check nobody can verify counts as medium until someone does.
- An accepted finding goes in the repo's `audits/accepted.md` with a reason and a review date, and stops counting until that date.

The [`audit`](skills/audit/SKILL.md) skill scores a whole app, or one branch before its PR. [`collect.sh`](skills/audit/collect.sh) runs the mechanical checks (typecheck, lint, tests, build, `bun audit`, knip, gitleaks, the rules sync, headers, and Lighthouse), and a rubric per area lists the checks an agent makes by reading the code and the live services.

### The design plan

`DESIGN.md` names each design token and says when to use it. Token values stay in `globals.css` and component specs stay in the component code, so nothing is written down twice and the plan is short enough to read before every UI change. Logos, reference screenshots, and mockups go under `design/`, and each one gets a line in the plan so an agent opens only the file a task needs. The section order follows the [DESIGN.md format](https://github.com/google-labs-code/design.md).

## Skills

| Skill | What it does | Loads |
|---|---|---|
| [`standards`](skills/standards/SKILL.md) | The default stack, and the code, UI, and security rules every project carries | When a repo has no `AGENTS.md` |
| [`new-project`](skills/new-project/SKILL.md) | Interviews you about a new app, recommends a stack and layout for its use cases, and sets up the repo with its own copy of the rules. Uses `grez-new`, from the `grez-starter` kit, when the stack fits it | On its own |
| [`sync-rules`](skills/sync-rules/SKILL.md) | Copies the shared rules into a repo's `AGENTS.md` and keeps every copy current | On its own |
| [`audit`](skills/audit/SKILL.md) | Scores an app 1 to 10 in six areas with evidence, then fixes or asks about every area below 9 | On its own |
| [`prd`](skills/prd/SKILL.md) | PRD template, statuses, and how to build against one | When a repo has no `prds/README.md` |
| [`convex`](skills/convex/SKILL.md) | Convex schema, query, mutation, and auth patterns | When a repo has no `docs/convex.md` |
| [`install-banner`](skills/install-banner/SKILL.md) | The install banner pattern for web apps, with a reference build to copy | On its own |
| [`design-plan`](skills/design-plan/SKILL.md) | The per-project design plan: `DESIGN.md` plus a `design/` folder | When setting a design direction |
| [`setup-hosting`](skills/setup-hosting/SKILL.md) | GitHub repo, Vercel project, environment variables, production deploy | `/setup-hosting` |

"On its own" means the agent decides from the description. A slash name means the skill runs only when you type it. In Codex the prefix is `$`.

## Install

You need git and bash. Tested on macOS.

```bash
git clone https://github.com/grezxune/grez-standards.git ~/grez-standards
~/grez-standards/scripts/install.sh
```

`install.sh` links each skill folder on its own, so skills from other repos and tools sit beside them:

| Link | Points to | Read by |
|---|---|---|
| `~/.claude/skills/<skill>` | `skills/<skill>` | Claude Code |
| `~/.agents/skills/<skill>` | `skills/<skill>` | Codex |
| `~/.local/bin/grez` | `bin/grez` | your shell |

The script is safe to re-run. If a real file or folder already sits at one of those paths, it is moved to `<name>.bak.<timestamp>` first. Each skills folder has to be a real folder. When one is a link to another folder, the script stops and says so, except a link from `~/.agents/skills` to `~/.claude/skills`, which it leaves alone.

To uninstall, delete the links.

## Change the rules

1. Edit a part in [`skills/standards/rules/`](skills/standards/rules), or the lint file.
2. Bump [`VERSION`](VERSION) in the same commit, and add its heading to [`CHANGELOG.md`](CHANGELOG.md). A new part or rule is a minor bump, a wording fix is a patch, and a change to the block's format is a major bump.
3. After it merges, each project picks the new version up on its next visit.

`grez version` warns when the rules changed after the last bump, and `grez status --behind` lists every project still waiting for its visit.

## Layout

```
skills/                    one folder per skill
skills/standards/rules/    the shared rules, one file per part
skills/standards/lint/     the UI lint file every repo with the ui part gets
skills/standards/motion/   the reference build and phone check for the motion part
skills/standards/rebuild/  the reference build for the rebuild part
VERSION                    the rules version every synced block names
bin/grez                   tracks projects, checks a repo on a visit, syncs, and audits
cli/                       the grez commands
scripts/install.sh         links the skills and the command into your home directory
assets/                    README images
AGENTS.md                  rules for working on this repo
```

## License

MIT. See [LICENSE](LICENSE).
