# Contributing

Bug reports and pull requests are welcome. For a larger change, open an issue first.

Before you open a pull request, run what CI runs:

```sh
cd app && dart format --set-exit-if-changed lib test && flutter analyze && flutter test
cd backend && npm run typecheck && npm test
```

Three rules:

- **No real benchmark data in the code or tests.** The data terms do not allow redistributing it. Use
  the made-up models in `backend/scripts/mock-mcp.mjs` and `app/test/fixtures.dart`. The README
  screenshots are the only exception.
- **No keys or sign-in in the app.** Only the backend talks to the MCP server.
- **Keep the call budget.** A test checks that a Free key stays under 100 calls a day.

A null in the data means "not measured". Show it as a dash, never as zero.

Report security problems privately through GitHub's "Report a vulnerability", not in an issue.
