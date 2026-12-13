## Where work runs

Work that a CI pipeline or a scheduled workflow would do runs where the app already runs:

- **Checks** run locally. The `check` script runs lint, typecheck, and tests, and passes before every push.
- **Deploy steps** run in the Vercel build. `vercel.json` sets `buildCommand` to `bun run build:vercel`. With Convex, that script runs `convex deploy --cmd 'bun run build'` with the deployment's `CONVEX_DEPLOY_KEY`, so the backend ships first and a failed backend deploy fails the build. A production build without the key fails too. Any other step a deploy needs, such as codegen, a schema check, or database migrations, goes in the same script.
- **Previews** are Vercel preview deployments, one for each pushed branch.
- **Scheduled work** runs as Convex cron jobs in `convex/crons.ts`, each calling an internal function. An app without Convex uses Vercel Cron in `vercel.json`, calling a route handler that checks `CRON_SECRET`.
- **Background work**, such as follow-ups after a webhook, retries, and slow imports, runs in Convex scheduled functions through `ctx.scheduler`. An app without Convex runs short follow-ups in `after()` from `next/server`, and longer work as a Vercel Cron job that picks up queued rows.
- **Backups** are the database host's scheduled backups: Convex's, turned on in the production deployment's settings, or the managed backups of a Postgres host such as Supabase.
- **Domains** get an offer to move their DNS to Vercel. When the project gets a domain, offer the owner to point its nameservers at Vercel, so its records are managed through the Vercel API. Ask every time, and keep DNS at the registrar when the owner says no. Turn on the domain's Vercel DNS zone before switching nameservers, or the domain stops resolving.
