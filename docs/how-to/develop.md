---
description: Set up a copy of the project, run it, test it and find your way with the Azu tools.
---

# Work on Authority itself

You need Crystal 1.22.3, Node 22 with pnpm, PostgreSQL, Redis and the [Azu CLI](https://github.com/azutoolkit/azu_cli). `AGENTS.md` holds the rules the code follows, for people and for AI agents.

## Set up

```bash
shards install
```

Copy `.env.example` to `.env`, fill in the two secrets, and make the database role that `.env.development` names (`authority`, with the password `authority`). Then check the machine:

```bash
azu doctor
```

```bash
azu db:setup
```

Build the console into `public/ui`:

```bash
cd frontend && pnpm install && pnpm deploy:local
```

## Run

```bash
azu dev
```

It builds, starts and rebuilds the server, and shows its requests, queries, jobs, sessions and routes. A build that fails keeps the running server. The panel **Console** evaluates Crystal in the project, such as `Authority::User.query.count`. In a browser, `http://localhost:4000/dev-dashboard` shows the same.

Mail and allowed changes need the worker beside it:

```bash
bin/authority worker
```

Without `MAIL_URL` it writes the mail to its log.

To work on the console alone, with made-up data and no server:

```bash
cd frontend && NUXT_PUBLIC_MOCK_MODE=true pnpm dev
```

## Test

| Command | Checks |
| --- | --- |
| `azu verify` | Format, types, contracts, access rules, lint and the specs |
| `azu test --filter NAME` | The examples that match |
| `pnpm typecheck && pnpm test` in `frontend/` | The console's types and unit tests |
| `pnpm test:e2e` in `frontend/` | Every page in a browser, both themes, on a phone, with axe |

One code or refresh token used many times at once, and one request answered by many people, are tried in simulated universes, where the scheduler, clock and network come from a seed:

```bash
crystal build spec/sim/single_use.cr -Dazu_sim -o single_use_sim && ./single_use_sim --seeds 50
```

## Work with an AI agent

`.mcp.json` starts `azu-mcp`, which lets a coding agent read the routes, queries, errors and schema of the running server. Install it from [azutoolkit/mcp](https://github.com/azutoolkit/mcp). `azu context --json` and `azu commands --json` describe the project and the CLI to any other tool.
