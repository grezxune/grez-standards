# grez-standards

How Grez Studios builds apps: the default stack, the shared rules every project carries in its `AGENTS.md`, and the skills and `grez` command that keep them current. `scripts/install.sh` links the skills into the home directory for Claude Code and Codex, so an edit here changes every later session on that machine. `grez sync` carries a rules change into every project.

## Project notes

- A rule belongs here when a developer on a Grez Studios app follows it, with or without an agent. How agents behave on one person's machine belongs in [ai-tools](https://github.com/grezxune/ai-tools). Nothing here depends on ai-tools.
- `skills/standards/rules/` is the one source for the rules every project carries. `skills/sync-rules/sync.sh` copies them word for word into a marked block of each project's `AGENTS.md`. Write them for any contributor, never for one person.
- A change to `skills/standards/rules/` or `skills/standards/lint/` bumps `VERSION` in the same commit: minor for a new part or rule, patch for a wording fix, major for a change to the block's format. Add a `CHANGELOG.md` heading for the new version. `bin/grez version` warns when the bump is missing.
- When a rule leaves a part, add it to `skills/sync-rules/retired.md` in the same commit.
- After a version bump merges, run `grez sync --all --pr` so every tracked project gets it.
- A skill's `description` loads in every session. Write what the skill is, then the cases that should trigger it, and nothing else.
- A skill that only runs by hand sets `disable-model-invocation: true` in its frontmatter, and `policy.allow_implicit_invocation: false` in `agents/openai.yaml` for Codex.
- Skills here point at each other by relative path, such as `../prd/SKILL.md`. A skill from another repo is named, never linked by path.
- Before writing or editing a skill or a rules part, read the `writing-for-agents` skill.

## Code

- Scripts are bash, start with `set -euo pipefail`, and are safe to re-run.
- Scripts run on the bash 3.2 that ships with macOS: no `mapfile`, no associative arrays, `${arr[@]+"${arr[@]}"}` for an array that may be empty, and no quote characters inside `${...}` within double quotes.
- After changing a script, run `bash -n` on it, then run it once.
- When a skill is added, removed, or changes how it loads, update the tables in `README.md`.

## Security

- This repo is public. Keep secrets, tokens, client names, and machine-specific paths out of every file.
- The `grez` registry lives in `~/.config/grez`, outside the repo, because it holds this machine's paths.

## Git

- Conventional Commits: `feat:`, `fix:`, `chore:`, `refactor:`.
- Branch as `feature/{name}`. Squash before merging.
- Update `CHANGELOG.md` for meaningful changes.

## Docs

- Writing: plain prose in docs, PR descriptions, and skill text. No em dashes, no puffery, no filler. Say what a thing does.
