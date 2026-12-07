## Next.js

- Use the App Router only. Never create a `pages/` directory.
- Components are server components by default. Make one a client component only where it needs interactivity.
- Give each entity state its own route: `create/`, `[id]/`, `[id]/update/`, `[id]/manage/`. Keep those states in separate routes.
