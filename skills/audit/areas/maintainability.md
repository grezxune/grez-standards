# Maintainability

A new contributor, or an agent with no history, can change the app safely and quickly.

- **Types check strictly.** Typecheck passes with `strict` on, with no `@ts-nocheck`, and every `@ts-ignore`, `@ts-expect-error`, or `any` carries a comment saying why. Verify: `typecheck.txt`, then search for each. Miss: high when typecheck fails, medium for a suppression without a reason.
- **Lint passes clean.** Lint passes with `--max-warnings=0`, and every app spreads `uiLibrary()`. Verify: `lint.txt` and the lint scripts. Miss: high when lint fails, medium when warnings are allowed.
- **Shared rules are current.** `sync.sh --check` passes. Verify: `sync-check.txt`. Miss: medium when the block is missing, low when it is behind.
- **Nothing is dead.** No unused files, exports, or dependencies, apart from the exceptions in the knip config. Verify: `knip.txt`. Miss: low, or medium past 20 items.
- **Dependencies are current.** Framework packages (Next.js, React, Convex, the auth library, TypeScript) are on their latest major version, and nothing is deprecated. Verify: `outdated.txt`. Miss: medium for a framework package a major behind, low otherwise.
- **Code lives by domain.** Each feature's code sits together, each table has one module that writes it, and domains import each other only through a stated seam. Verify: the folder layout and cross-domain imports. Miss: medium.
- **Patterns live once.** Logic or markup that appears in three or more places is a shared function or component. Verify: read the largest folders for repeats. Miss: low, or medium when the copies have drifted apart.
- **Docs match the code.** The README covers setup, env vars, and deploys. The project notes in `AGENTS.md` are true. Each shipped feature has a PRD, and `CHANGELOG.md` covers recent changes. Verify: read each against the code. Miss: medium for a wrong instruction, low for a missing one.
