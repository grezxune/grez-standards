# Reliability

The app does what it says every time, and when something fails, it fails loud to us and gently to the user.

- **Tests pass.** The project's test script passes on a clean checkout. Verify: `test.txt`. Miss: high.
- **Rules have tests.** Each permission rule, sign-in gate, money movement, and data write that other data depends on has a test that fails when the rule breaks. Verify: map each rule to its test. Miss: high for an untested permission or money rule, medium for others.
- **Errors reach us.** Errors from the browser, the server, and Convex reach error monitoring in production, under the project's telemetry standard: the OpenTelemetry API in app code, Sentry as the backend, nothing sensitive. Verify: the monitoring setup and a recent event in its dashboard. Miss: high.
- **Every route can fail gently.** The app has `global-error.tsx` and `not-found.tsx`, and every route that loads data sits under an `error.tsx`. Verify: list them against the routes. Miss: medium.
- **Outside calls are bounded.** Every call to an outside service (AI, email, payments, other APIs) has a timeout, retries with backoff when a retry is safe, and leaves the user a clear state when it fails. Verify: read each call. Miss: medium.
- **Repeats are harmless.** Webhooks, scheduled jobs, and retried actions can run twice with one effect, deduplicated on an event or job ID. Verify: read each one. Miss: high when a repeat moves money or sends a message, medium otherwise.
- **Data stays whole.** The schema validates every table. Deleting a record deletes or blocks what depends on it. Schema changes ship in steps (widen, migrate, narrow), so the deployed app always reads its data. Verify: the schema, delete paths, and recent schema changes. Miss: high.
- **Multi-step writes are atomic.** A write that must change several records together happens in one mutation, or records its progress so a failed step can resume. Verify: read writes that span tables. Miss: high.
