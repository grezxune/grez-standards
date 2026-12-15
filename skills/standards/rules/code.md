## Code

- bun is the package manager.
- Never use `@ts-nocheck`. Fix the types.
- Import everything explicitly.
- Before writing code, find the code that already does part of the job. When a request redoes that work, or reverses a decision a PRD or test records, say so and propose the smaller path first. The person asking may be counting on you for the engineering judgment.
- After every change, run build, typecheck, and lint for what you touched, plus targeted tests for the changed behavior. Merge only when every test passes.
- Tests cover the edges of the changed behavior as well as the case asked for: the first and last moment of a date range, a blank or missing value, and records saved by an older version.
