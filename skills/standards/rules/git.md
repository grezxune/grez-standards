## Git

- Conventional Commits: `feat:`, `fix:`, `chore:`, `refactor:`.
- Branch as `feature/{name}`. Squash before merging.
- Every pull request bumps the version by semantic versioning. Major is for a change that breaks saved data, an API, or a promise users rely on. Minor is for a new feature or a change in what the app does. Patch is for everything else, such as a fix, a doc, or a test. Before 1.0.0, a breaking change bumps the minor version.
- The repo has one version: `version` in the root `package.json`, or in a monorepo, in the main app's `package.json`.
- `CHANGELOG.md` has a heading for each version, such as `## 1.4.0 (2026-12-17)`, with that pull request's changes under it. The top heading names the current version.
