## Security

- No hardcoded secrets, keys, or credentials. Environment variables only.
- Validate tokens server-side. Never trust client state.
- Never trust a client-supplied `userId`, `email`, or `role` for authorization. Derive identity from the verified server session, then enforce ownership against stored records.
- Deny by default. Missing auth, missing ownership, or identity mismatch fails immediately.
- Filter on the server. Pass each view's filters, search, sort, and page as query arguments, and return only the rows and fields the current user needs for that view. A client never receives a full collection to filter, sort, or trim itself.
- Validate and sanitize untrusted input at every boundary: API, server actions, database writes, webhooks.
- Log errors with enough context to debug and no sensitive payloads.
- A security test, and a PRD line that says never, record decisions the project owner made. A change that needs one of them changed goes in its own pull request, titled with the decision, for the owner to decide. Every other pull request leaves them as they are.
- A change that deletes or overwrites what someone built keeps a way back: the previous version stays where it can be restored. A one-time clear of production data starts with a backup, and its run steps say so.
