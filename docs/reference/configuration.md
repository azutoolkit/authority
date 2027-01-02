---
description: The environment of the server, and the settings an administrator changes while it runs.
---

# Configuration

## Environment

The server and the worker read the same variables. A file `.env` beside the server works too; the process environment wins over it. `.env.example` lists them all.

| Variable | Default | |
| --- | --- | --- |
| `AUTHORITY_URL` | `http://localhost:4000` | The address people reach the server at, without a path: the issuer of every token. `https`, except on `localhost`. **Required in production** |
| `DATABASE_URL` | | PostgreSQL. **Required** |
| `REDIS_URL` | `redis://localhost:6379/0` | |
| `MAIL_URL` | Mail goes to the log | `smtp://user:password@host:587` or `smtps://…`. **Required in production** |
| `MAIL_FROM` | `no-reply` at the host of `AUTHORITY_URL` | The sender, as `Name <address>` |
| `SESSION_SECRET` | A new one at each start | Encrypts the browser's cookie. **Required in production** |
| `AUTHORITY_SECRETS_KEY` | A new one at each start | Encrypts secrets in the database. **Required in production; keep a copy** |
| `TRUSTED_PROXIES` | None | Addresses or ranges of the proxies whose `X-Forwarded-For` is believed, separated by commas |
| `CRYSTAL_ENV` | `development` | `production` in the image. Production and staging refuse to start without their secrets |
| `HOST`, `PORT` | `127.0.0.1`, `4000` | Where it listens. `0.0.0.0` in the image |
| `LOG_LEVEL` | `INFO` | |
| `DATABASE_POOL_SIZE` | `20` | Connections to PostgreSQL of each process |
| `PERFORMANCE_MONITORING` | `false` | Records requests for `/dev-dashboard`, in development only |
| `AUTHORITY_ACCOUNT_PASSWORD` | | Read by the [command line](command-line.md) instead of asking |

### The dashboard for production

Off by default. [Look at production](../how-to/look-at-production.md) explains it. Only the server reads these, not the worker.

| Variable | Default | |
| --- | --- | --- |
| `REMOTE_DASHBOARD_PEOPLE` | | Who may look: `name ssh-ed25519 AAAA…`, several separated by `;`. Opens the listener |
| `REMOTE_DASHBOARD_APPROVERS` | | In the same form, who has to approve each visit. Nobody approves their own |
| `REMOTE_DASHBOARD_EDIT` | | `tasks` lets them run the [tasks for production](../how-to/look-at-production.md#change-something), each signed. Nothing when it is not set |
| `REMOTE_DASHBOARD_REQUIRE_TOUCH` | `false` | Takes only hardware keys that were touched: the approver's, or without approvers the visitor's |
| `REMOTE_DASHBOARD_ENABLED` | | `false` closes the dashboard whatever the lists say |
| `REMOTE_DASHBOARD_URL` | `AUTHORITY_URL` | The name of the deployment that a visitor signs for: an `https` address without a path |
| `REMOTE_DASHBOARD_PORT` | `7070` | The port on `127.0.0.1` |

## Settings

An administrator changes these in the console. All processes use the new value within five seconds.

| Setting | Name | Default | |
| --- | --- | --- | --- |
| Shortest password | `password_min_length` | `12` | Characters a new password needs. Existing passwords keep working. 8 to 72. |
| Failed sign-ins before a lock | `lockout_threshold` | `5` | Wrong passwords in a row that lock an account for a while. 3 to 100. |
| Length of a lock in minutes | `lockout_minutes` | `15` | How long a locked account refuses every password. 1 to 1440. |
| Second factor for the console | `two_factor_console` | `false` | Everyone who uses the console sets up an authenticator app before anything else. |
| Session lifetime in hours | `session_hours` | `12` | A person signs in again after this long, whatever they do. 1 to 720. |
| Idle time in minutes | `session_idle_minutes` | `120` | A session unused for this long ends. 5 to 43200. |
| People may sign up | `sign_up` | `false` | Shows a sign-up page. Off, only administrators make accounts. |
| Sign up with another provider | `social_sign_up` | `false` | Makes an account on the first sign-in with Google, GitHub and the like. Off, people connect one to an account they have. |
| Access token lifetime in minutes | `access_token_minutes` | `15` | An application that checks tokens by itself accepts one until it expires, even when it was revoked here. 1 to 1440. |
| Longest time without signing in, in days | `refresh_token_days` | `30` | An application that stays signed in sends the person back here after this long. 1 to 365. |
| Idle time of an application in days | `refresh_token_idle_days` | `14` | An application that does not renew its access for this long sends the person back here. 1 to 365. |

A variable named `AUTHORITY_` and the name in capitals, such as `AUTHORITY_SIGN_UP=true`, sets one from outside and locks it: the console shows the value and does not let anybody change it.
