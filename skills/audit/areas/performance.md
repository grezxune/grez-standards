# Performance

Fast on a mid-range phone on a slow network, and cheap to run as the data grows.

## Budgets

The defaults below hold unless the project's `AGENTS.md` sets its own. Measure real visits at the 75th percentile when Vercel Speed Insights has data, and Lighthouse's mobile run otherwise.

| Measure | Budget | High when over |
|---|---|---|
| Largest Contentful Paint | 2.5 s | 4 s |
| Interaction to Next Paint (lab: Total Blocking Time) | 200 ms | 500 ms (lab: 600 ms) |
| Cumulative Layout Shift | 0.1 | 0.25 |
| JavaScript per route, compressed: an app page | 365 kB | 650 kB |
| JavaScript per route, compressed: a content page | 200 kB | 365 kB |

A measure over budget is medium, and high past the last column. Verify: `lighthouse-*.json` summaries in `collect.txt`, the project's bundle budget output, or Speed Insights.

An app page is one a person works in, usually signed in: a dashboard, an editor, a live view. A content page is one a person reads: marketing, docs, legal, a landing page. The two JavaScript rows follow the 75th-percentile baseline in Alex Russell's "The Performance Inequality Gap, 2024": an interactive page loads in 3 seconds with up to 365 kB of script and in 5 seconds with up to 650 kB. A content page gets less, because its words and pictures should show without script. Next.js with React and a Convex client starts near 160 kB before any of the app's own code.

## Checks

- **Queries read through indexes.** Every Convex query on a table that grows uses `withIndex` or `withSearchIndex`, and pages or caps its results. Verify: read each query for `.filter(` on a table and for `.collect()` without a bound. Miss: high on a page every user loads, medium elsewhere.
- **No query per row.** A view loads its data in one query or a fixed few, never one per item in a list. Verify: read list views and the queries they call. Miss: medium.
- **Server components by default.** `"use client"` sits on the interactive leaves, never on a page or layout that only renders. Verify: `use-client.txt`. Miss: medium.
- **Images and fonts are optimized.** Images go through `next/image` with `sizes`, and fonts through `next/font`. Verify: search for `<img` and font `<link>` tags. Miss: medium on a main route, low elsewhere.
- **Slow work leaves the request.** AI calls, email, imports, and other slow work run in actions or scheduled functions, and the screen shows progress. Verify: read each slow path. Miss: medium.
- **Motion holds on a phone.** An app with the `motion` part passes `phone-check.mjs` from the reference build on its main pages: no script writes an element as the page scrolls, no screen stays blank after a swipe, and nothing in the page's flow resizes when the address bar hides. Verify: `conform.txt` (the `motion.*` checks), then run the phone check against a production build or the preview. Miss: high when a swipe leaves half the screen blank or an effect trails the scroll, medium for any other failure.
- **Static stays static.** Pages that don't depend on the user are prerendered or cached. Verify: the build output and each page's data calls. Miss: low.
