# Security

Every server entry point is a door. Each check below asks whether every door is locked, so a check passes only when it holds at every entry point, not a sample.

**Entry points** are Convex queries, mutations, actions, and HTTP actions, Next.js route handlers and server actions, and webhooks. `collect.sh` lists the Convex functions in `convex-functions.txt`.

- **Secrets stay out of git.** No key, token, or password in the repo or its history, and every `.env*` file other than `.env.example` is gitignored. Verify: `gitleaks.txt`, `.gitignore`. Miss: critical for a live secret, high for a revoked or test one.
- **Identity comes from the session.** Every entry point that reads or changes private data gets the caller from the verified session, and authorizes nothing from a `userId`, `email`, or `role` the client sent. Verify: read each one. Miss: critical.
- **Every record is checked.** Every entry point that touches a record checks the caller's right to that record (ownership, membership, or permission), or carries a comment saying why it is public. Verify: read each one against the schema's owner fields. Miss: critical when another user's data can be read or changed, high otherwise.
- **Input is validated.** Every Convex function declares `args` validators. Every route handler and server action parses its input with a schema before using it. Verify: read each one. Miss: high.
- **Webhooks are signed.** Every webhook verifies the sender's signature (Stripe, Svix for Resend) before reading the body. Verify: read each handler. Miss: critical when the webhook moves money or grants access, high otherwise.
- **Views get only their rows.** Each query returns the rows and fields its view shows to this user, filtered and paged on the server. Verify: compare each query's return value with the screen that calls it. Miss: high when it sends fields the user may not see, medium when it sends extra rows the user may see.
- **Dependencies have no known holes.** `bun audit` shows no advisory in a package the app ships. Verify: `bun-audit.json`. Miss: the advisory's severity, with moderate as medium.
- **Responses send security headers.** Production pages send `Content-Security-Policy` (with `frame-ancestors`), `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, and `Referrer-Policy`. Verify: `headers-*.txt`. Miss: medium for each missing header.
- **Costly and public actions are rate-limited.** Sign-in, sign-up, public forms, and every action that spends money or sends a message (AI calls, email, SMS) limit calls per user or per IP. Verify: read each one. Miss: high for an action that spends money or sends a message, medium otherwise.
- **Sign-in is configured tight.** Session cookies are `Secure`, `HttpOnly`, and `SameSite`. OAuth redirect URIs and trusted origins list only the app's own origins. Verify: the auth config and the provider's console. Miss: high.
- **Uploads are checked.** The server checks each upload's type and size before storing it, and serves user files with their stored content type. Verify: read the upload path. Miss: high when a file can run as HTML or script on the app's origin, medium otherwise.
- **Logs carry no personal data.** Logs, errors, and traces carry IDs, counts, and fixed strings, never tokens, passwords, message bodies, or personal data. Verify: read every log, error report, and span attribute that includes a variable. Miss: high.
- **Sensitive actions leave a trail.** Role changes, deletes, exports, and payouts record who did what and when, in a table the actor can't edit. Verify: read each one. Miss: medium.
