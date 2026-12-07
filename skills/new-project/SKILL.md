---
name: new-project
description: Set up a new project repo, or align an existing repo with my standards.
---

# New projects

Every project carries the shared rules in its own `AGENTS.md`, so a contributor or a cloud session without my setup follows the same engineering practices. `../sync-rules/SKILL.md` writes them as a block that every later sync keeps current. Project-specific rules go outside the block as the project grows.

Paths that start with `../` are relative to this skill's folder.

## Files

- `AGENTS.md`: the project's own sections, then the shared rules block. Codex, Cursor, and most other agents read this file.
- `CLAUDE.md`: the single line `@AGENTS.md`, so Claude Code loads the same rules.
- `prds/README.md`: the body of `../prd/SKILL.md`, so contributors have the PRD template.
- `DESIGN.md` and `design/`, when the project has UI. Follow `../design-plan/SKILL.md`.
- The component library, when the project has UI: the library folder, the `/dev/ui` gallery with its coverage test, and the lint rule. The sync copies the lint rule to `eslint/ui-library.mjs`, and each app's eslint config spreads `uiLibrary()` from it. `../standards/rules/ui.md` describes all three.
- `docs/convex.md`: the body of `../convex/SKILL.md`, when the project uses Convex.
- `CHANGELOG.md` with an empty `## Unreleased` section.

The copies in `prds/` and `docs/` drop the frontmatter, address any contributor rather than me, and lose anything that doesn't fit the project: helpers, roles, and examples it doesn't have.

## Writing AGENTS.md

Write the project's own sections, then add the shared rules block with `../sync-rules/SKILL.md`:

```markdown
# {Project name}

{One or two sentences: what the product does and who uses it.}

## Stack
{The stack this project uses, one line each. Only what is installed or decided.}

## Project notes
{Facts a contributor can't get from reading the code: domain terms, non-obvious architecture, gotchas. Omit for a new project.}

<!-- BEGIN:ai-tools-rules ... -->
{Written by the sync. Never edited by hand.}
<!-- END:ai-tools-rules -->
```

Write the project's own sections for any contributor: one imperative line per rule, every path inside the repo, "we" or the reader, never "me". Keep them under 80 lines.

## Existing projects

Read the project's current `CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `README.md`, and `DESIGN.md` or `UxStyle.md` first, then:

- Add the shared rules block, and clear out the old copies of its rules, with `../sync-rules/SKILL.md`.
- Move `UxStyle.md` to `DESIGN.md` the way `../design-plan/SKILL.md` describes.
- Where the project's docs already cover a topic in their own terms, such as a contributing guide or a Convex section with the project's helper names, add the missing rules to the matching section there. Skip copying a skill body that would contradict them.
- Create the files that are still missing.
- When screens carry their own styling, moving them onto a component library touches most of the UI. Propose it as its own change and ask before starting.
- Follow the project's own change process (branch, gate, changelog) for this change too.

## Done when

- `../sync-rules/sync.sh --check <repo>` passes, and the sync skill's own checks hold.
- Outside the shared block, nothing in the project's agent files points outside the repo or says "me".
- For a project with UI, `/dev/ui` loads in development and its coverage test passes. Scrolled to the bottom, its sidebar and header are still in place.
- For an existing project, every project-specific rule from the old files still has a home.
