---
name: new-project
description: Interviews me about a new app, recommends a stack and layout that fit its use cases, and sets up the repo. Use to start a project, choose or rethink a project's stack, or align an existing repo with my standards.
---

# New projects

A new project starts with an interview, not a template. Its stack and layout come from what the app does, so two apps can land on different databases. Every project then carries the shared rules in its own `AGENTS.md`, so a contributor or a cloud session without my setup follows the same engineering practices.

Paths that start with `../` are relative to this skill's folder. An existing repo skips to "Existing projects".

## 1. Interview

Grill me in rounds of up to four questions. Lead each question with the answer you'd pick and why, so I can accept it in a word. Press on every vague answer: when I say "track orders", ask what an order holds, who touches it, what happens to it in order, and what must never happen to it. Skip a question an earlier answer settled.

1. **The app.** What it does, in one sentence. Who uses it, as roles (visitors, customers, staff, admins, partners), and about how many of each. Whether owners need to tailor access past those roles: policies of their own, one person's exceptions, access to chosen records only, or access that ends on a date. What it replaces: a spreadsheet, an old database, another app, paper. What data comes over from it.
2. **Use cases.** The three to six jobs the app does, each one sentence for one role. Walk the most important one step by step. For every job: what it reads and writes, whether someone else must see the change live, and whether it takes money, files, search, AI, email or texts, a schedule, or another system.
3. **Data.** How the records relate. Which reports people need, and how often new ones come up. Rules the data must never break, such as a double booking or negative stock. How much data one customer or team builds up in a year. Who reads the data outside the app. What is sensitive. Whether accounts belong to organizations, and whether one organization's data must be restorable on its own.
4. **Surfaces.** A public site, and who edits its words and pictures. The signed-in app. Staff tools. Several apps sharing one sign-in. Phone use, offline use, and what the phone must do that a browser can't. Domains and brands.
5. **Constraints.** Monthly budget, deadline, who builds it and who keeps it running, and accounts or contracts that already exist.

Done when every use case has an answer for its data, live updates, money, files, and outside systems, and every condition in `stacks.md` that could move a layer off its default has an answer.

## 2. Recommend

Read `stacks.md` and choose each layer from the answers. Present:

- The layout: each app and package, with its role.
- One line per layer: the choice, the answers that decided it, the runner-up, and the answer that would flip it.
- The monthly cost at launch, and at ten times the use.
- The risks this stack carries for this app, and how the first schema and design handle each one.

Done when I approve the stack or change a layer.

## 3. Record

- `docs/stack.md`: each layer's choice, its reason, the runner-up, and what would change it, under the date. A later change adds a dated entry, so the reasons survive the people who chose them.
- `prds/{app}.md`: the interview as a draft PRD in the template from `../prd/SKILL.md`. The problem, the roles and flows, and one requirement per use case.

## 4. Set up the repo

- `AGENTS.md`: the project's own sections, then the shared rules block, written by `../sync-rules/SKILL.md` with the parts the stack calls for. Codex, Cursor, and most other agents read this file.
- `CLAUDE.md`: the single line `@AGENTS.md`, so Claude Code loads the same rules.
- `prds/README.md`: the body of `../prd/SKILL.md`, so contributors have the PRD template.
- `DESIGN.md` and `design/`, when the project has UI. Follow `../design-plan/SKILL.md`.
- The component library, when the project has UI: the library folder, the `/dev/ui` gallery with its coverage test, and the lint rule. The sync copies the lint rule to `eslint/ui-library.mjs`, and each app's eslint config spreads `uiLibrary()` from it. `../standards/rules/ui.md` describes all three.
- `docs/convex.md`: the body of `../convex/SKILL.md`, when the project uses Convex.
- `version` set to `0.1.0` in `package.json`, and `CHANGELOG.md` with a `## 0.1.0 (<today>)` heading for the setup.

The copies in `prds/` and `docs/` drop the frontmatter, address any contributor rather than me, and lose anything that doesn't fit the project: helpers, roles, and examples it doesn't have.

### Writing AGENTS.md

```markdown
# {Project name}

{One or two sentences: what the product does and who uses it.}

## Stack
{The stack this project uses, one line each. Only what is installed or decided. `docs/stack.md` has the reasons.}

## Project notes
{Facts a contributor can't get from reading the code: domain terms, non-obvious architecture, gotchas. Omit for a new project.}

<!-- BEGIN:grez-standards ... -->
{Written by the sync. Never edited by hand.}
<!-- END:grez-standards -->
```

Write the project's own sections for any contributor: one imperative line per rule, every path inside the repo, "we" or the reader, never "me". Keep them under 80 lines.

## Existing projects

Read the project's current `CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `README.md`, and `DESIGN.md` or `UxStyle.md` first, then:

- Add the shared rules block, and clear out the old copies of its rules, with `../sync-rules/SKILL.md`.
- Move `UxStyle.md` to `DESIGN.md` the way `../design-plan/SKILL.md` describes.
- Where the project's docs already cover a topic in their own terms, such as a contributing guide or a Convex section with the project's helper names, add the missing rules to the matching section there. Skip copying a skill body that would contradict them.
- Create the files that are still missing. Write `docs/stack.md` from what the code shows and what I can tell you about why.
- When screens carry their own styling, moving them onto a component library touches most of the UI. Propose it as its own change and ask before starting.
- Follow the project's own change process (branch, gate, changelog) for this change too.

To rethink one layer of an existing project's stack, run the interview rounds that bear on it, then steps 2 and 3 for that layer.

## Done when

- I approved the stack, and `docs/stack.md` and the draft PRD record it.
- `../sync-rules/sync.sh --check <repo>` passes, and the sync skill's own checks hold.
- Outside the shared block, nothing in the project's agent files points outside the repo or says "me".
- For a project with UI, `/dev/ui` loads in development and its coverage test passes. Scrolled to the bottom, its sidebar and header are still in place.
- For an existing project, every project-specific rule from the old files still has a home.
