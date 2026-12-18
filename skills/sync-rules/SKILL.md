---
name: sync-rules
description: Copies the shared rules into a project's AGENTS.md and keeps them current. Use to add the rules to an existing repo, to update a repo that `grez here` says is behind, or to find repos whose rules are behind.
---

# Sync rules

Each project carries the shared rules in a block of its root `AGENTS.md`, so anyone who runs an agent in the repo follows them, with or without my setup. `sync.sh` in this folder writes that block from `../standards/rules/`, word for word, so every project's copy matches the source:

```markdown
<!-- BEGIN:grez-standards v2.0.0 quality code ui security git writing prds -->
...
<!-- END:grez-standards -->
```

The marker names the block's parts. Everything outside the block belongs to the project: its title, stack, notes, and its own rules. A project rule wins over a block rule when the two conflict.

## Parts

`quality`, `code`, `security`, `git`, and `writing` go in every repo. Add each of these that applies:

| Part | Applies when |
|---|---|
| `next` | The repo has a Next.js app. |
| `ui` | The repo has UI. |
| `motion` | The app animates as the page scrolls, or reveals content as it scrolls into view. |
| `install` | The app offers to install itself on the home screen. |
| `rebuild` | The site replaces a client's old site. |
| `authorization` | People sign in and hold different access, through roles or custom policies, in the app or inside a shared record such as a team, workspace, or league. |
| `deploy` | The repo deploys to Vercel. |
| `prds` | The repo has `prds/`. |
| `convex` | The repo uses Convex and has `docs/convex.md`. |

The `quality` part asks each PRD for a Quality section. When a repo with `prds/README.md` gets the part, add that section to its template from `../prd/SKILL.md`.

The marker also carries the version of the rules, the repo's `VERSION` file, so each project shows which rules it has. Blocks synced before 2.0.0 carry the old `ai-tools-rules` marker. `sync.sh` reads it and writes the new marker in its place.

## The grez command

`bin/grez`, linked into `~/.local/bin` by `scripts/install.sh`, tracks every project that carries the block in a registry outside this repo, in `~/.config/grez`. Run `grez help` for its options.

- `grez status --prs` lists each tracked project's version on its default branch, its open sync pull request, and its last check. Start here.
- `grez status --behind` lists the projects still waiting for a visit.
- `grez here` checks the repo you are in before your first change: it updates this machine's grez-standards, then says when the branch is behind its upstream or the block is behind the current rules. A session hook can run `grez here --hook` in the folder a session starts in.
- `grez changes <version>` prints the changelog entries of every version after the one a repo has.
- `grez discover <code folder> --add` tracks every repo that has the block, on its default branch or a sync branch.
- `grez sync <project>... --pr` updates a repo that has the block without touching its checkout. It works in a temporary worktree, commits to the open sync pull request's branch or a new `feature/shared-rules`, pushes, and opens the pull request when none is open. `--add-part <part>` adds a part.
- `grez audit --all` runs `../audit/conform.sh`, the static check of each rule a project carries, and saves the results for `status`.

## Update a repo on a visit

A new rules version reaches a project the next time an agent works in it. A version bump opens no pull requests and starts no builds. When `grez here` says a repo is behind, update it before your first change, in the branch you work on:

1. When `grez here` says the branch is behind its upstream, pull it. A new branch starts from the base branch as it is on origin.
2. Run `grez sync .` from the repo's root. It rewrites the block, and the lint file with the `ui` part, in the working tree.
3. Delete every rule from `retired.md` that appears in the repo's agent files, inside or outside the block.
4. Run `grez changes <the version the block had>`. Bring the repo in line with each change it lists. When one needs more than a small edit, such as new checks in `build:vercel`, tell me what it needs and ask before you start it.
5. Run `grez audit . --local`. List each failure for me, with the change that explains it when there is one.
6. Add the update to the repo's changelog, under the version the pull request bumps to, and commit it with the work, or as its first commit. Tell me what it changed.

`grez sync <repo> --pr` updates a repo through its own pull request instead. Use it only when I ask to roll a version out now.

## Add the block to a repo

1. Read the repo's agent files: the root `AGENTS.md`, `CLAUDE.md`, and `CONTRIBUTING.md`, and every `AGENTS.md` or `CLAUDE.md` under `apps/` and `packages/`.
2. When `CLAUDE.md` holds rules of its own, move them into `AGENTS.md`, with `git mv CLAUDE.md AGENTS.md` when there is no `AGENTS.md` yet so the history follows. Leave `CLAUDE.md` as the single line `@AGENTS.md`.
3. Run `sync.sh --parts "<parts>" <repo>`. It puts the block at the end of `AGENTS.md`, ahead of a closing Next.js block, and creates `CLAUDE.md` as `@AGENTS.md` when there is none.
4. Sort every line outside the block, in every agent file:
   - A **copy** says what a block rule says, in any wording. Delete it. When it also carries a project detail, such as a file path or a boundary the shared rule leaves out, keep that detail as a project line.
   - A **retired** rule matches `retired.md`. Delete it.
   - An **override** contradicts a block rule. Check the code for which one is true today, then ask me which one wins and keep the winner: the project line, or nothing.
   - Everything else is the project's own. Keep it. A project rule that is stricter than a shared one and would fit every repo goes on a list for me, as a candidate for the shared set.

   Delete a section heading once nothing is left under it.
5. Each app's own `AGENTS.md` keeps only what applies to that app. Agents load the root file from any folder in the repo, so the root block covers every app.
6. Delete every rule from `retired.md` that appears in the repo's agent memory.

## The lint rule

With the `ui` part, `sync.sh` also copies `../standards/lint/ui-library.mjs` to `eslint/ui-library.mjs` in the repo, and reports each Next.js app whose eslint config does not import it. Wire each one:

1. Spread `uiLibrary()` from that file into the app's `eslint.config.mjs`, after the Next.js configs.
2. Delete the app's own rules for `className`, `style`, CSS imports, class helpers, and browser dialogs. Move what was project-specific into `uiLibrary()`'s options: exempt files, the library's class helper, extra selectors or import bans.
3. Run the app's lint. When screens still style themselves, wiring them is the move onto the library, a change of its own. Tell me how many files fail, and leave that app unwired until I say. `sync.sh --check` keeps reporting it until then.

## Find repos that are behind

`grez status --behind` lists every tracked project not on the current version and exits 1 when there are any. `sync.sh --check <repo>...` checks working trees, tracked or not. It writes nothing. It prints each block or lint file that is missing or stale, and each app whose lint skips the shared file, and exits 1 if any is. A folder that only groups projects, such as `clients/jacoby`, stands for the projects inside it, so `sync.sh --check ~/code/grez-studios/*/*` checks every repo.

## Change the shared rules

Edit `../standards/rules/` and bump `VERSION` in the same commit. Projects pick the new version up on their next visit. A new part or rule is a minor bump, a wording fix is a patch, and a change to the block's format is a major bump. `grez version` warns when the rules changed after the last bump. When a rule leaves a part, add it to `retired.md` in the same commit, so the next sync of every repo deletes its old copies too.

## Done when

- `sync.sh --check <repo>` passes.
- No agent file in the repo has a copy, a retired rule, or an override I did not pick.
- `CLAUDE.md` is `@AGENTS.md`, or imports it.
- The change follows the repo's own process: its branch, its changelog, its pull request. Commit only when I ask.
