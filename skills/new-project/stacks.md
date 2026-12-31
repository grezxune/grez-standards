# Stack guide

Choose each layer from the interview's answers. The first option in each layer is the default. Move off it when an answer below calls for it, and name that answer in the recommendation.

## Layout

A **single app** fits one audience, or a few public pages in front of the signed-in app: one Next.js app with its backend folder beside it.

A **monorepo** (bun workspaces) fits two or more audiences or domains. Each surface is an app, and shared parts are packages:

| Folder | Role | Add it when |
|---|---|---|
| `apps/site` | Public pages. Holds no session. | The product has a marketing site. |
| `apps/app` | The signed-in product. | Always. |
| `apps/hq` or `apps/admin` | Staff tools: people and roles, feature flags, support. | Staff work differs from what customers do. |
| `apps/accounts` | One sign-in page and session for every app, across subdomains. | Two or more apps sign people in. |
| `apps/studio` | Sanity Studio. | The public site's content comes from Sanity. |
| `packages/ui` | The component library every app draws. | Always, in a monorepo. |
| `packages/backend` or `packages/core` | Convex functions and schema, or with Postgres the schema, migrations, auth, and the permission catalog. | Always. |
| `packages/content`, `packages/mail` | The Sanity client and queries, and email templates. | Two apps share them. |

## Data

**Convex** is the default. Choose **Postgres on Supabase** when any of these holds:

- The app brings existing SQL, or replaces a relational database whose queries carry the business logic.
- Reports join many tables or use window functions, or new reports come up often and each one shouldn't need a deploy.
- The data has rules the database should enforce: deletes blocked by references, unique values, check constraints, triggers.
- People or tools outside the app read the data directly: an accountant, a BI tool, another system.
- One action must read or write more than a few thousand records at once, or one customer's data grows large and its reports scan all of it.

Convex wins when people must see each other's changes live (shared boards, chat, live scores, dashboards), data is scoped per user or team and views read a page at a time, and jobs, search, and the backend's types should live in one TypeScript codebase. Postgres gets live updates too, through Supabase Realtime, at the cost of a trigger and a subscription per table.

With Convex, design for its costs from the first schema:

- A transaction reads a limited number of documents and bytes (Convex's limits page has the current numbers). Page every list, keep counts in tally tables, and run bulk edits as background jobs.
- Convex bills the bytes functions read, and a live query resends its whole result whenever anything it read changes. Keep long text and large fields off the rows a list reads.
- An index can't cover an array of IDs. Model many-to-many links as a table.
- A schema change takes three deploys: widen, backfill, narrow.
- A backup restores the whole deployment. A product that must restore one customer needs its own per-customer export.
- Media that many people load goes in S3, where serving it costs less. See Files.

With Postgres:

- Supabase gives Postgres with point-in-time restore, Realtime, and `pg_cron` as one service.
- Kysely with SQL migrations, so the database owns the schema.
- Tests and local dev run on PGlite or embedded Postgres, one process per data folder. Neither has pgvector, so tests store vectors as plain arrays.

## Auth

Better Auth, with Google first. With Convex it runs inside Convex through `@convex-dev/better-auth`. With Postgres it lives in the core package. Authorization stays in server code, where tests can cover it, rather than in database policies. Several apps share one `accounts` app.

## Content

Pages a non-developer edits, such as events, news, and marketing copy, come from Sanity, with Studio as its own app. Copy only developers change lives in the repo. **Grez CMS**, the starter kit's `cms` module, is the runner-up: the client edits pages in its Studio, and Grez Hub decides who may. Choose it once Grez CMS is open to that client.

## Payments

Stripe, server-side only: Checkout for purchases and subscriptions, Connect for marketplaces and payouts. One app owns every Stripe call. Bookings or sales the business already runs on another platform stay there.

## Files

With Convex, Convex storage holds documents and small uploads. S3 behind CloudFront, created through the `aws-kit` skill, holds images and media served at volume, large files, and every app's files on Postgres.

## Email

Resend. Our projects share one Resend team and its per-second rate limit, so every app sends through a queue: the Convex Resend component, or a job table.

## Search and AI

Convex search indexes, or with Postgres trigram indexes for names and pgvector for meaning. Model calls and embeddings go through OpenRouter, server-side only, with the model chosen per task. Prompts and replies stay out of logs and traces.

## Jobs and deploys

`../standards/rules/deploy.md` says where checks, deploy steps, scheduled work, and backups run for each data choice.

## Observability

The OpenTelemetry API in app code with Sentry as the backend, no session replay, and nothing sensitive in any event. Amplitude when the product needs usage analytics.

## Phones

A responsive web app that installs as a PWA. Expo (React Native) when the app needs what a browser can't reach, such as background location, Bluetooth, or a store listing.
