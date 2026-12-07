# Performance

Fast on a mid-range phone on a slow network, and cheap to run as the data grows.

## Budgets

The defaults below hold unless the project's `AGENTS.md` sets its own. Measure real visits at the 75th percentile when Vercel Speed Insights has data, and Lighthouse's mobile run otherwise.

| Measure | Budget | High when over |
|---|---|---|
| Largest Contentful Paint | 2.5 s | 4 s |
| Interaction to Next Paint (lab: Total Blocking Time) | 200 ms | 500 ms (lab: 600 ms) |
| Cumulative Layout Shift | 0.1 | 0.25 |
| JavaScript per route, compressed | 200 kB | 400 kB |

A measure over budget is medium, and high past the last column. Verify: `lighthouse-*.json` summaries in `collect.txt`, or Speed Insights.

## Checks

- **Queries read through indexes.** Every Convex query on a table that grows uses `withIndex` or `withSearchIndex`, and pages or caps its results. Verify: read each query for `.filter(` on a table and for `.collect()` without a bound. Miss: high on a page every user loads, medium elsewhere.
- **No query per row.** A view loads its data in one query or a fixed few, never one per item in a list. Verify: read list views and the queries they call. Miss: medium.
- **Server components by default.** `"use client"` sits on the interactive leaves, never on a page or layout that only renders. Verify: `use-client.txt`. Miss: medium.
- **Images and fonts are optimized.** Images go through `next/image` with `sizes`, and fonts through `next/font`. Verify: search for `<img` and font `<link>` tags. Miss: medium on a main route, low elsewhere.
- **Slow work leaves the request.** AI calls, email, imports, and other slow work run in actions or scheduled functions, and the screen shows progress. Verify: read each slow path. Miss: medium.
- **Static stays static.** Pages that don't depend on the user are prerendered or cached. Verify: the build output and each page's data calls. Miss: low.
