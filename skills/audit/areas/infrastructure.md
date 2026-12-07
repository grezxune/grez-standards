# Infrastructure

Shipping is routine, a bad deploy is cheap to undo, data survives anything, and someone hears about trouble before users do.

- **Environments are separate.** Development, preview, and production each have their own app and backend deployments, and production data stays in production. Verify: Vercel and Convex projects and env var names. Miss: high.
- **Env vars are listed.** `.env.example` names every variable the app reads, without values, and each environment sets the ones it needs. Verify: compare `process.env` reads with `.env.example` and each environment's variable names. Miss: medium.
- **Checks run before every push.** One `check` script runs lint, typecheck, and tests, and it passes on `main`. Verify: `package.json`, `typecheck.txt`, `lint.txt`, and `test.txt`. Miss: high when it fails on `main`, medium when there is no single script.
- **Work runs where the app runs.** Deploy steps run in the Vercel build, scheduled work in Convex crons or Vercel Cron, and background work in Convex scheduled functions or `after()`, the way the `deploy` rules describe. Verify: `vercel.json`, the build script, `convex/crons.ts`, and `workflows.txt`. Each file there moves to one of those places. Miss: medium.
- **Deploys go in order.** A production deploy pushes the backend before the app that calls it, and stops when the backend deploy fails or has no deploy key. Verify: the `build:vercel` script and a recent production deploy log. Miss: high.
- **Rollback is one step.** A bad deploy can be rolled back in minutes, and the previous app version still works against the current backend. Verify: Vercel instant rollback, and that schema changes stay compatible for one release. Miss: medium.
- **Data is backed up.** Production data has scheduled backups, and a restore has been tested within the last year. Verify: the database host's backup settings, and the date of the last restore test in the project's docs. Miss: critical with no backups, medium when no restore was tested.
- **Someone gets alerted.** Error spikes and downtime alert a person: error monitoring alerts, plus an uptime check on the production URL. Verify: alert rules and their recipients. Miss: high.
- **Spend has a ceiling.** Usage stays within each plan. Every path that spends money per call (AI, email, SMS) has a per-user cap, and the accounts that bill have spend alerts. Verify: plan usage pages and the capped paths. Miss: high when an anonymous user can trigger spend, medium otherwise.
- **The business owns its accounts.** Hosting, backend, domain, payment, and sign-in provider accounts belong to the business, have two-factor sign-in, and have a second owner. Verify: ask the user. Miss: medium.
- **Domains are tidy.** HTTPS everywhere, one canonical host with the other redirecting to it, and DNS records managed in one place. Verify: `headers-*.txt` and the DNS records. Miss: low.
