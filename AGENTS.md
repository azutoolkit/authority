# Working in authority

`authority` is an Azu web application written in Crystal, created with the Azu CLI (`azu`).
The module is `Authority` and the entry point is `src/authority.cr`. This file is for AI coding agents and
for people who are new to the project: it says how to find out what is here, how to run things, and which
rules the code follows.

## Start here

```bash
azu context --json    # this project: versions, database, models, routes, jobs, env names (reads files only)
azu commands --json   # every azu command with its options (the CLI described as data)
azu doctor --json     # is this machine ready: Crystal, shards, database, env, port
```

## Running azu without a terminal

- Add `--json` and you get exactly one JSON document on stdout; log lines go to stderr.
- Exit codes: `0` done, `1` it ran and failed, `2` the call was wrong (unknown option, bad value) and nothing changed.
- A destructive command (`db:drop`, `db:reset`, `db:rollback`, `session:clear`) asks first. Without a terminal it
  ends with exit code 2 instead: pass `--yes` when the change is intended, and `--dry-run` first where it exists.
- `azu <command> --help` prints the options and never runs the command.
- `azu dev`, `azu console` and `azu joobq` are interactive screens for a person. Do not start them from a script.

## Everyday commands

```bash
shards install                         # dependencies
azu db:setup                           # create the database and run the migrations
azu db:status --json                   # which migrations are applied
azu db:migrate                         # run pending migrations
azu routes --json                      # the routes, exact (compiles the app)
azu test                               # crystal spec (azu test --filter NAME runs matching examples)
azu test --json                        # the counts and the failing examples as one JSON document
azu verify --json                      # format, type check, lint and specs as one JSON document
crystal tool format --check src spec   # formatting, as CI checks it
shards build                           # compile to bin/authority
```

## Generating code

Prefer the generators to hand-written boilerplate: they keep names, files, schema and templates in step.

```bash
azu generate scaffold Post title:string body:text published:bool --dry-run   # lists the files, writes nothing
azu generate scaffold Post title:string body:text published:bool --yes       # writes them
azu undo --dry-run                                                           # what the last generate would revert
azu undo                                                                     # revert it (files edited since are kept)
```

`azu commands --json` lists the generator types (`generators`) and the field types (`field_types`). Fields are
`name:type`, with `user:references` for a foreign key. After a generator that adds a table, run `azu db:migrate`.

## Documentation for the installed versions

After `shards install` the documentation of each library, at the version this project uses, is on disk.
Read it there instead of answering from memory: these libraries change between releases.

| Library | Start at | For |
| --- | --- | --- |
| Azu | `lib/azu/docs/SUMMARY.md` | endpoints, request contracts, responses, templates, channels, handlers |
| CQL | `lib/cql/docs/SUMMARY.md` | models, queries, migrations, schema |
| JoobQ | `lib/joobq/docs/SUMMARY.md` | background jobs, queues, the worker (when the project has jobs) |
| Azu, for agents | `lib/azu/docs/reference/api/mcp.md`, `lib/azu/docs/reference/api/structured.md` | offering endpoints to AI agents as MCP tools (`require "azu/mcp"`, `mcp_tool`), and reading a model's JSON into a request contract (`Azu::Structured`); azu 1.7.0 and later |

`lib/` is installed code: read it, never edit it.

## Where things are

| Path | Holds |
| --- | --- |
| `src/authority.cr` | Boot: loads `.env`, configuration, the handler pipeline |
| `src/endpoints/<plural>/<action>_endpoint.cr` | One route each: `Authority::Posts::CreateEndpoint` |
| `src/requests/` | Input contracts: `Azu::Request` structs with `validate` |
| `src/pages/` and `public/templates/` | Response pages and their Jinja templates |
| `src/services/` | Business logic the endpoints call |
| `src/api/` | The administration API for the console: `/api/v1`, described at `/api/v1/openapi.json` |
| `frontend/` | The console at `/ui/`: Nuxt built to static files in `public/ui`, handed out by `src/middleware/console.cr`. `frontend/README.md` |
| `src/oauth/` | How Authly is configured, and its stores on PostgreSQL and Redis |
| `src/middleware/` | The browser's session, `OAuthHandler` (in front of `Authly::Handler`), refusals as responses |
| `src/mailers/` | Mail. It is queued, and sent by the worker: `authority worker` (also in development) |
| `src/tasks/production.cr` | What a listed person may run on a deployed server from the remote dashboard, each change signed. They call the services below and decide nothing about access but lifting a lock |
| `src/models/` | CQL models. Each includes `Record` (`src/models/record.cr`), which names the key type and the schema |
| `src/db/schema.cr`, `src/db/migrations/` | Table declarations and timestamped migrations |
| `docs/` | The documentation, listed in `docs/SUMMARY.md`. A change of behaviour changes its page too |
| `config/jobs.yml` | The queues, for `azu dev` and `azu jobs:status` |
| `src/cli/` | The tasks of the `authority` binary: `accounts:create`, `accounts:role`, ... |
| `spec/` | Specs, mirroring `src/` |

## Rules the code follows

- An endpoint is `Azu::Endpoint(Request, Response)` with exactly one response type. An action that writes
  answers with a redirect and status 303 (`Azu::Response::Empty`); an action that renders returns its page.
  Never a union of response types.
- Input goes through a request struct and its `validate` rules before a service sees it.
- Names follow `Authority::<Plural>::<Action><Layer>` and the file path follows the name.
- Templates autoescape. Use `| safe` only on HTML this application built itself (the CSRF tag), never on a
  value that came from a user. Every form carries the CSRF field.
- Secrets are read with `Azu::Env.secret("NAME")`. The value lives in `.env` (git-ignored); the name is listed
  in `.env.example`. Never write a secret into source, a template, a spec or a log line, and never commit `.env`.
- A schema change is a new migration (`azu generate migration ...`) with a reversible `change` method; `azu db:migrate`
  regenerates `src/db/schema.cr` from the database, so do not edit that file by hand. Do not edit a migration that
  has been applied.
- SQL values are bound as parameters through CQL; never interpolate input into SQL.

## Rules of this project

This is a server that other applications trust to say who someone is. On top of the rules above:

- **Accounts change through `Authority::Accounts`**, sessions through `Authority::Sessions`, settings through
  `Authority::Settings`. They check who is asking (`Actor`), protect the last super admin and write the audit log. Do not
  update those tables from an endpoint.
- **Audit every change.** Use `Audit.critical` for anything that changes who has access: the record is written first, and
  without it the change does not happen. Never put a password, token, code or key in a record or a log line.
- **Tokens and codes are stored as digests** and shown once. Secrets that must be read back are encrypted.
- **Say the same thing for every failed sign-in**: a message, a status or a delay must not tell whether an account exists.
- A service refuses with a `Refusal` (`Invalid`, `Forbidden`, `Conflict`, `NotFound`), whose message may be shown.
  Any other exception is a fault.
- **Authly answers the protocol** (`/oauth/*`, `/.well-known/*`). Do not write an endpoint for something it serves: change
  `src/oauth/configuration.cr`, or `src/middleware/oauth_handler.cr` for what must happen before it.
- **What may happen once is claimed with one `UPDATE`** (`Claim.won?`): a code, a mailed link, a device decision. A model's
  `update_all` reads the keys first, so two requests can both believe they won.
- **The administration API** (`src/api/`, `/api/v1`) is an Azu app of its own. Every route and the role it needs is a line in
  `src/api/routes.cr`: do not write `get "/x"` in an endpoint there, which would also put it on the site. An endpoint calls
  a service and wraps the answer in a view (`src/api/views/`); it checks no permission itself. Name services in full there
  (`Authority::Clients`): `Clients` is the module of endpoints.
- A change to the API changes `spec/golden/*.json`: `UPDATE_GOLDEN=1 crystal spec spec/golden`, and read the difference.
- Redirect with `Redirects.send` in a handler (`HTTP::Server::Response#redirect` encodes the address a second time) and with
  `ReturnPath` for an address that came from the browser.
- The pages work without JavaScript, and the content security policy allows none. Form writes carry `_csrf`.
- A model says `include Record` and no `db_context`: its table is the plural of its name. The generators write
  `include CQL::ActiveRecord::Model(...)` and `db_context`: replace both lines. `azu context` does not list models that
  include `Record`; look in `src/models/`.
- Names used for sorting and paging are ULID keys (`Model(String)`); foreign keys are `String` too.
- The specs need PostgreSQL and Redis, and empty the database named by `.env.test`.
- A bug fix comes with a spec that fails without it.
- `spec/sim/single_use.cr` uses one code and one refresh token many times at once, in seeded universes (`azu/sim`; its
  first lines say how to run it). Run it after a change to `src/oauth/token_store.cr`; a failure names a seed to replay.
- **The console** (`frontend/`) only calls `/api/v1` and decides nothing: a change of the API goes into `types/api.ts`, the
  contract and both drivers. It has no inline style or script and no `data:` font, or the content policy stops it; the tests
  in `frontend/e2e/live` see that, the ones on made-up data do not.

## Before you say it is done

```bash
azu verify      # or azu verify --json
shards build
```

`azu verify` runs, in order, `crystal tool format --check src spec`, a type check of the first target in `shard.yml`, ameba when it
is installed, and the specs (as `CRYSTAL_ENV=test`), and stops at the first step that fails. With `--json` it answers
one document: `failed_step` names the step, and the step says what went wrong (the files to format, the compiler's
file, line and message, the lint issues, the failing examples). `shards build` also links the binary, which the
type check does not.

Both must pass. If one fails, report its output; do not skip or delete the failing spec.

When `azu.contracts.lock` exists, `azu verify` also compares what the app promises (its `expects`/`ensures`/`invariant`
contracts, every request `validate` rule and the OpenAPI document) with that file. A change to one fails with
`failed_step: "contracts"`, `error: "spec_mutation"` and the before and after of each promise. Do not make the run
green by accepting it yourself: show the person the changes (`azu contracts:accept --dry-run`) and leave
`azu contracts:accept` to them.

When the app declares durable runs (azu/runs), `azu runs:list --json` and `azu runs:show <id> --json` show what they
are doing and which approval step waits for a person. Deciding one is not yours: tell the person the run and the
step, and leave `azu runs:approve` to them (it needs a terminal).
