---
name: audit
description: Scores an app 1 to 10 in security, reliability, performance, infrastructure, maintainability, and design, with evidence for every finding. Use when asked to audit an app or a change, or before a release.
---

# Audit

An audit holds the app to the quality bar in `../standards/rules/quality.md`: six areas, each scored by its worst open finding, 9 as the floor. Read it first. The bands, the severities, and what to do below 9 live there, and the project's `AGENTS.md` may carry the same text in its shared block.

Paths that start with `../`, `areas/`, or `collect.sh` are relative to this skill's folder.

## Areas

Each area has a rubric: a list of checks, each with how to verify it and the severity of a miss.

| Area | Rubric |
|---|---|
| Security | `areas/security.md` |
| Reliability | `areas/reliability.md` |
| Performance | `areas/performance.md` |
| Infrastructure | `areas/infrastructure.md` |
| Maintainability | `areas/maintainability.md` |
| Design | `areas/design.md` |

A project overrides a check or a budget in its own `AGENTS.md`, outside the shared block. The project's line wins.

## Full audit

1. **Collect evidence.** Run `collect.sh <repo>`, adding `--url <address>` for the production home page and each main route. It runs the mechanical checks, including `conform.sh`, the static check of each rule the project carries, writes each one's output to a folder outside the repo, and prints the folder's path and one line per check. Done when it prints the summary.
2. **Score each area.** Apply every check in the area's rubric to the code, the evidence folder, and the live services. Read Vercel, Convex, and GitHub settings through their CLIs or MCP servers, names and settings only, never a secret's value. Where you can start subagents, give each area its own, in parallel, with its rubric, `quality.md`, and the evidence folder. Done when every check has one result: pass, a finding, not verified (with the access that would verify it), or not applicable (with the reason).
3. **Apply accepted findings.** Read `audits/accepted.md`. A finding with an entry whose review date is still ahead goes under Accepted and doesn't count. An expired entry counts again, and the report says it expired.
4. **Write the report** to `audits/YYYY-MM-DD.md` in the format below, with each area's score from the previous report beside the new one. In a public repo, keep the findings out of the repo, since they tell an attacker where to look: write the report to the evidence folder and commit only the scores table.
5. **Resolve every area below 9**, the way `quality.md` says. Fix security and data-loss findings and report them. Put every other finding that keeps an area below 9 to the user in one batch, grouped by area, each with the fix you recommend and what it costs. Then fix, record, or leave each one as the user chose, and score the changed areas again. Done when every area is 9 or higher, or the user has chosen for every finding that keeps one below.

## Change audit

For a branch, before its PR. Apply each area's checks to what the diff touches, `git diff <base>...HEAD`, and run the project's lint, typecheck, and tests. Skip `collect.sh` and the report file. List findings in the PR description under `## Quality`, one line each with its severity, and resolve any medium or worse the way step 5 does.

## Finding

Each finding names its area, severity, and the check it fails, then:

- what is wrong, in one sentence;
- evidence: `path:line`, a command and its output, or a URL;
- the fix.

One finding per root cause. Ten queries that skip the same permission check are one finding that lists all ten.

## Report

```markdown
# Audit YYYY-MM-DD

Commit `<sha>` on `<branch>`. Production: <url>.

| Area | Score | Last | Worst open finding |
|---|---|---|---|
| Security | 9 | 6 | Low: one-line summary |
| Reliability | | | |
| Performance | | | |
| Infrastructure | | | |
| Maintainability | | | |
| Design | | | |
| **Overall** | | | The lowest area |

## Findings

### Security
- **High: <check>.** What is wrong. Evidence: `path:line`. Fix: the fix.

## Not verified
- <check>: the access that would verify it.

## Accepted
- <finding>: accepted by <name> on YYYY-MM-DD until YYYY-MM-DD. <reason>.
```

`audits/accepted.md` is one table, newest first:

```markdown
| Finding | Area | Accepted by | On | Review by | Reason |
|---|---|---|---|---|---|
```
